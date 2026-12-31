#!/usr/bin/env python3
"""Fills in everything App Review needs, attaches a build, and gathers it into one submission.

The words live in asc_listing.json. App Privacy answers stay with the owner.
App Review contact details are filled only when missing, and logs never print them.
Nothing goes to Apple for review unless `submit` is asked for by name.
"""

from __future__ import annotations

import hashlib
import json
import time
from pathlib import Path
from typing import Any, Callable, Optional

import asc_presubmission as presub
import sync_app_store_connect as sync

HERE = Path(__file__).resolve().parent
LISTING = HERE / "asc_listing.json"
ACHIEVEMENT_IMAGES = HERE / "asc_achievement_images"
IAP_SCREENSHOTS = HERE / "asc_iap_review"
# Game Center leaderboard images use the same 1024x1024 RGB requirement as achievements.
LEADERBOARD_IMAGE = ACHIEVEMENT_IMAGES / "nailsOneMillion.png"
REVIEW_CONTACT = {
    "contactFirstName": "Nicholas",
    "contactLastName": "Scott",
    "contactEmail": "nikuhluss@gmail.com",
}
# The shop doesn't fit on one screen, so each purchase gets the picture it can be seen in.
IAP_PICTURES = {
    "pro-and-small-crate": ("pro1", "bb1"),
    "crates": ("bb2", "bb3", "bb4"),
    "colors-1": ("hbs1", "hdb1", "ho1"),
    "colors-2": ("hp1", "hsg1"),
    "colors-3": ("ht1", "hw1", "hy1"),
}
OPEN_SUBMISSION = "READY_FOR_REVIEW"
KEYWORDS_MAX, DESCRIPTION_MAX, PROMO_MAX, NOTES_MAX = 100, 4000, 170, 4000


def load_listing(path: Path = LISTING) -> dict[str, Any]:
    listing = json.loads(path.read_text(encoding="utf-8"))
    for key, limit in (("keywords", KEYWORDS_MAX), ("description", DESCRIPTION_MAX), ("promotionalText", PROMO_MAX), ("reviewNotes", NOTES_MAX)):
        if not 0 < len(listing[key]) <= limit:
            raise SystemExit(f"{key} must be 1 to {limit} characters, got {len(listing[key])}")
    return listing


def iap_kind(product_id: str) -> str:
    """Which review note a purchase uses."""
    if product_id == "pro1":
        return "pro1"
    return "crate" if product_id.startswith("bb") else "color"


def iap_picture(product_id: str) -> Path:
    name = next(name for name, products in IAP_PICTURES.items() if product_id in products)
    return IAP_SCREENSHOTS / f"{name}.png"


def ref(kind: str, ident: str) -> dict[str, Any]:
    return {"data": {"type": kind, "id": ident}}


def body(kind: str, *, ident: Optional[str] = None, attributes: Any = None, relationships: Any = None) -> dict[str, Any]:
    data: dict[str, Any] = {"type": kind}
    for key, value in (("id", ident), ("attributes", attributes), ("relationships", relationships)):
        if value:
            data[key] = value
    return {"data": data}


def optional(client: sync.ASCClient, path: str, params: Optional[dict[str, Any]] = None) -> Optional[dict[str, Any]]:
    """The one resource at `path`, or None when Apple has nothing there yet."""
    status, answer = client.get_json(path, params=params, allow_statuses={404})
    return None if status == 404 else (answer or {}).get("data")


def patch_changes(client: sync.ASCClient, item: dict[str, Any], wanted: dict[str, Any]) -> str:
    current = item.get("attributes") or {}
    changes = {k: v for k, v in wanted.items() if current.get(k) != v}
    if not changes:
        return "ok"
    client.patch_json(f"/v1/{item['type']}/{item['id']}", body(item["type"], ident=item["id"], attributes=changes))
    return "updated"


def upload(client: sync.ASCClient, api: str, kind: str, picture: Path, parent: dict[str, Any], *, checksum: bool) -> str:
    """Reserve, send, commit, then wait a little for Apple to process it."""
    data = picture.read_bytes()
    _status, reserved = client.post_json(
        f"/{api}/{kind}",
        body(kind, attributes={"fileName": picture.name, "fileSize": len(data)}, relationships=parent),
    )
    if client.dry_run:
        return "would-upload"
    item = reserved["data"]
    sync.execute_upload_operations(client, item["attributes"].get("uploadOperations") or [], data)
    done: dict[str, Any] = {"uploaded": True}
    if checksum:
        done["sourceFileChecksum"] = hashlib.md5(data).hexdigest()
    path = f"/{api}/{kind}/{item['id']}"
    client.patch_json(path, body(kind, ident=item["id"], attributes=done))
    state = "UNKNOWN"
    for attempt in range(sync.IMAGE_POLL_ATTEMPTS):
        if attempt:
            time.sleep(sync.IMAGE_POLL_DELAY_SECONDS)
        state = delivery_state(optional(client, path)) or "UNKNOWN"
        if state == "FAILED":
            raise sync.ASCError(f"Apple could not process {picture.name}")
        if state == "COMPLETE":
            break
    return f"uploaded ({state})"


def delivery_state(item: Optional[dict[str, Any]]) -> Optional[str]:
    return (((item or {}).get("attributes") or {}).get("assetDeliveryState") or {}).get("state")


# MARK: Steps


def set_categories(client: sync.ASCClient, app_id: str, listing: dict[str, Any]) -> str:
    info = sync.find_editable_app_info(client, app_id)
    if info is None:
        return "skipped: no editable App Info"
    names = ("primaryCategory", "primarySubcategoryOne", "primarySubcategoryTwo")
    _status, answer = client.get_json(f"/v1/appInfos/{info['id']}", params={"include": ",".join(names)})
    links = ((answer or {}).get("data") or {}).get("relationships") or {}
    if all((((links.get(n) or {}).get("data")) or {}).get("id") == listing[n] for n in names):
        return "ok"
    client.patch_json(
        f"/v1/appInfos/{info['id']}",
        body("appInfos", ident=info["id"], relationships={n: ref("appCategories", listing[n]) for n in names}),
    )
    return "updated"


def set_words(client: sync.ASCClient, version: dict[str, Any], listing: dict[str, Any]) -> str:
    loc = presub.find_version_localization(client, version["id"])
    if loc is None:
        raise sync.ASCError("No en-US version localization")
    return patch_changes(client, loc, {k: listing[k] for k in ("description", "keywords", "promotionalText")})


def set_review_notes(client: sync.ASCClient, version: dict[str, Any], listing: dict[str, Any]) -> str:
    wanted = {"notes": listing["reviewNotes"], "demoAccountRequired": False}
    detail = optional(client, f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail")
    current = (detail or {}).get("attributes") or {}
    for key, value in REVIEW_CONTACT.items():
        if not current.get(key):
            wanted[key] = value
    if detail:
        return patch_changes(client, detail, wanted)
    client.post_json(
        "/v1/appStoreReviewDetails",
        body("appStoreReviewDetails", attributes=wanted, relationships={"appStoreVersion": ref("appStoreVersions", version["id"])}),
    )
    return "created"


def set_manual_release(client: sync.ASCClient, version: dict[str, Any]) -> str:
    return patch_changes(client, version, {"releaseType": "MANUAL"})


def set_content_rights(client: sync.ASCClient, app_id: str) -> str:
    _status, answer = client.get_json(f"/v1/apps/{app_id}")
    current = ((answer or {}).get("data") or {}).get("attributes") or {}
    if current.get("contentRightsDeclaration"):
        return "ok"
    client.patch_json(
        f"/v1/apps/{app_id}",
        body("apps", ident=app_id, attributes={"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}),
    )
    return "updated"


def prepare_purchase(client: sync.ASCClient, iap: dict[str, Any], listing: dict[str, Any]) -> str:
    product = iap["attributes"]["productId"]
    kind = iap_kind(product)
    done = []
    if iap["attributes"].get("reviewNote") != listing["iapReviewNotes"][kind]:
        client.patch_json(
            f"/v2/inAppPurchases/{iap['id']}",
            body("inAppPurchases", ident=iap["id"], attributes={"reviewNote": listing["iapReviewNotes"][kind]}),
        )
        done.append("note")
    shot = optional(client, f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot")
    if delivery_state(shot) not in {"COMPLETE", "UPLOAD_COMPLETE"}:
        if shot:
            client.delete(f"/v1/inAppPurchaseAppStoreReviewScreenshots/{shot['id']}", allow_statuses={404})
        picture = iap_picture(product)
        parent = {"inAppPurchaseV2": ref("inAppPurchases", iap["id"])}
        done.append("screenshot " + upload(client, "v1", "inAppPurchaseAppStoreReviewScreenshots", picture, parent, checksum=True))
    return ", ".join(done) or "ok"


def app_territories(client: sync.ASCClient, app_id: str) -> set[str]:
    """Where the app itself is sold, so purchases are never offered anywhere else."""
    everywhere = client.paginate("/v1/territories", params={"limit": "200"})
    return set(presub.desired_available_territories([t["id"] for t in everywhere]))


def sell_purchase_in(client: sync.ASCClient, iap: dict[str, Any], territories: set[str]) -> str:
    """Apple keeps a purchase at MISSING_METADATA until it is on sale somewhere."""
    if not territories:
        raise sync.ASCError("No territories found for the app")
    current = optional(client, f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseAvailability")
    if current:
        path = f"/v1/inAppPurchaseAvailabilities/{current['id']}/availableTerritories"
        if {t["id"] for t in client.paginate(path, params={"limit": "200"})} == territories:
            return "ok"
    client.post_json(
        "/v1/inAppPurchaseAvailabilities",
        body(
            "inAppPurchaseAvailabilities",
            attributes={"availableInNewTerritories": presub.AVAILABLE_IN_NEW_TERRITORIES},
            relationships={
                "inAppPurchase": ref("inAppPurchases", iap["id"]),
                "availableTerritories": {"data": [{"type": "territories", "id": t} for t in sorted(territories)]},
            },
        ),
    )
    return f"on sale in {len(territories)} territories"


def turn_on_game_center(client: sync.ASCClient, version: dict[str, Any]) -> str:
    if optional(client, f"/v1/appStoreVersions/{version['id']}/gameCenterAppVersion"):
        return "ok"
    client.post_json("/v1/gameCenterAppVersions", body("gameCenterAppVersions", relationships={"appStoreVersion": ref("appStoreVersions", version["id"])}))
    return "created"


def game_center_items(client: sync.ASCClient, app_id: str, kind: str) -> list[dict[str, Any]]:
    detail = optional(client, f"/v1/apps/{app_id}/gameCenterDetail")
    return client.paginate(f"/v1/gameCenterDetails/{detail['id']}/gameCenter{kind}s", params={"limit": "50"}) if detail else []


def set_leaderboard_picture(client: sync.ASCClient, item: dict[str, Any]) -> str:
    done = []
    for loc in client.paginate(f"/v1/gameCenterLeaderboards/{item['id']}/localizations", params={"limit": "50"}):
        image = optional(client, f"/v1/gameCenterLeaderboardLocalizations/{loc['id']}/gameCenterLeaderboardImage")
        if delivery_state(image) in {"COMPLETE", "UPLOAD_COMPLETE"}:
            continue
        if image:
            client.delete(f"/v1/gameCenterLeaderboardImages/{image['id']}", allow_statuses={404})
        parent = {"gameCenterLeaderboardLocalization": ref("gameCenterLeaderboardLocalizations", loc["id"])}
        done.append(upload(client, "v1", "gameCenterLeaderboardImages", LEADERBOARD_IMAGE, parent, checksum=False))
    return ", ".join(done) or "ok"


def set_achievement_picture(client: sync.ASCClient, item: dict[str, Any]) -> str:
    picture = ACHIEVEMENT_IMAGES / f"{item['attributes']['vendorIdentifier'].rsplit('.', 1)[-1]}.png"
    done = []
    for loc in client.paginate(f"/v1/gameCenterAchievements/{item['id']}/localizations", params={"limit": "50"}):
        image = optional(client, f"/v1/gameCenterAchievementLocalizations/{loc['id']}/gameCenterAchievementImage")
        if delivery_state(image) in {"COMPLETE", "UPLOAD_COMPLETE"}:
            continue
        if image:
            client.delete(f"/v1/gameCenterAchievementImages/{image['id']}", allow_statuses={404})
        parent = {"gameCenterAchievementLocalization": ref("gameCenterAchievementLocalizations", loc["id"])}
        done.append(upload(client, "v1", "gameCenterAchievementImages", picture, parent, checksum=False))
    return ", ".join(done) or "ok"


def attach_build(client: sync.ASCClient, app_id: str, version: dict[str, Any], number: str) -> str:
    builds = client.paginate("/v1/builds", params={"filter[app]": app_id, "filter[version]": number, "limit": "5"})
    build = next((b for b in builds if b["attributes"].get("processingState") == "VALID" and not b["attributes"].get("expired")), None)
    if build is None:
        raise sync.ASCError(f"Build {number} isn't ready on App Store Connect")
    current = optional(client, f"/v1/appStoreVersions/{version['id']}/build")
    if current and current["id"] == build["id"]:
        return "ok"
    client.patch_json(f"/v1/appStoreVersions/{version['id']}/relationships/build", ref("builds", build["id"]))
    return f"attached build {number}"


# MARK: Submission


def draft_versions(client: sync.ASCClient, app_id: str) -> list[tuple[str, str, str]]:
    """Purchases, achievements and the leaderboard that have never been reviewed: (relationship, type, id)."""
    found = []
    sources = [("inAppPurchase", iap["id"], "inAppPurchases") for iap in sync.fetch_existing_iaps(client, app_id).values()]
    for kind in ("Achievement", "Leaderboard"):
        sources += [(f"gameCenter{kind}", item["id"], f"gameCenter{kind}s") for item in game_center_items(client, app_id, kind)]
    for name, ident, collection in sources:
        versions = client.paginate(f"/v2/{collection}/{ident}/versions", params={"limit": "10"})
        states = [((version.get("attributes") or {}).get("state")) for version in versions]
        print(f"  {name} {ident}: version states={states or ['none']}")
        for version in versions:
            state = (version.get("attributes") or {}).get("state")
            if state in {"PREPARE_FOR_SUBMISSION", "READY_FOR_REVIEW", "READY_TO_SUBMIT", "WAITING_FOR_REVIEW"}:
                found.append((f"{name}Version", f"{name}Versions", version["id"]))
    return found


def associated_errors(body: Any) -> list[str]:
    """Apple hides the real submit blockers in meta.associatedErrors."""
    found = []
    errors = (body or {}).get("errors") if isinstance(body, dict) else None
    for err in errors or []:
        associated = ((err or {}).get("meta") or {}).get("associatedErrors") or {}
        for resource, items in associated.items():
            for item in items or []:
                found.append(f"{resource}: {item.get('code')} {item.get('title')}: {item.get('detail')}")
    return found


def gather(client: sync.ASCClient, app_id: str, version: dict[str, Any]) -> tuple[Optional[str], list[str]]:
    """Puts everything into one draft submission. Apple answers with whatever is still missing."""
    drafts = client.paginate("/v1/reviewSubmissions", params={"filter[app]": app_id, "filter[state]": OPEN_SUBMISSION, "limit": "5"})
    if drafts:
        submission = drafts[0]["id"]
    else:
        _status, made = client.post_json(
            "/v1/reviewSubmissions",
            body("reviewSubmissions", attributes={"platform": "IOS"}, relationships={"app": ref("apps", app_id)}),
        )
        if client.dry_run:
            return None, []
        submission = made["data"]["id"]
    problems = []
    drafts_found = draft_versions(client, app_id)
    print(f"  draft items besides the version: {len(drafts_found)}")
    # First-time IAPs and Game Center items have to travel with the version.
    for name, kind, ident in drafts_found + [("appStoreVersion", "appStoreVersions", version["id"])]:
        try:
            client.post_json(
                "/v1/reviewSubmissionItems",
                body("reviewSubmissionItems", relationships={"reviewSubmission": ref("reviewSubmissions", submission), name: ref(kind, ident)}),
            )
        except Exception as exc:  # noqa: BLE001
            # The launch script runs as __main__, so its ASCError is not sync.ASCError.
            if type(exc).__name__ != "ASCError":
                problems.append(f"{name}: {type(exc).__name__}: {exc}")
                continue
            payload = getattr(exc, "body", None)
            text = f"{exc} {json.dumps(payload if isinstance(payload, dict) else None)}"
            if "already" in text.lower() or "duplicate" in text.lower():
                print(f"  {name}: already in the draft submission", flush=True)
                continue
            problems.append(f"{name}: {text[:4000]}")
            details = associated_errors(payload)
            if details:
                for detail in details:
                    problems.append(f"{name} associated: {detail}")
                    print(f"  associated: {detail}", flush=True)
            else:
                problems.append(f"{name} associated: none returned")
                print("  associated: none returned", flush=True)
    return submission, problems


def run_launch(client: sync.ASCClient, app_id: str, *, build: str = "", gather_items: bool = False, submit: bool = False) -> int:
    listing = load_listing()
    version = presub.find_editable_app_store_version(client, app_id)
    if version is None:
        raise SystemExit("No App Store version is open for editing")
    failures = 0

    def step(name: str, action: Callable[[], str]) -> None:
        nonlocal failures
        try:
            print(f"  {name}: {action()}")
        except (sync.ASCError, OSError) as exc:
            failures += 1
            print(f"  {name}: FAILED {exc}")

    print("\n== Listing")
    step("categories", lambda: set_categories(client, app_id, listing))
    step("description, keywords, promo", lambda: set_words(client, version, listing))
    step("copyright", lambda: patch_changes(client, version, {"copyright": listing["copyright"]}))
    step("manual release", lambda: set_manual_release(client, version))
    step("content rights", lambda: set_content_rights(client, app_id))
    step("review notes", lambda: set_review_notes(client, version, listing))
    print("\n== In-app purchases")
    territories = app_territories(client, app_id)
    for product, iap in sorted(sync.fetch_existing_iaps(client, app_id).items()):
        step(product, lambda iap=iap: prepare_purchase(client, iap, listing))
        step(f"{product} countries", lambda iap=iap: sell_purchase_in(client, iap, territories))
    print("\n== Game Center")
    step("on for this version", lambda: turn_on_game_center(client, version))
    for item in game_center_items(client, app_id, "Leaderboard"):
        step(item["attributes"]["vendorIdentifier"], lambda item=item: set_leaderboard_picture(client, item))
    for item in game_center_items(client, app_id, "Achievement"):
        step(item["attributes"]["vendorIdentifier"], lambda item=item: set_achievement_picture(client, item))
    if build:
        print("\n== Build")
        step("build", lambda: attach_build(client, app_id, version, build))
    if failures or not (gather_items or submit):
        return 1 if failures else 0

    print("\n== Submission")
    submission, problems = gather(client, app_id, version)
    for problem in problems:
        print(f"  still needed: {problem}")
    if problems:
        _status, latest = client.get_json(f"/v1/appStoreVersions/{version['id']}")
        attrs = ((latest or {}).get("data") or {}).get("attributes") or {}
        print(f"  version state: {attrs.get('appStoreState')} release={attrs.get('releaseType')}")
        return 1
    print("  everything is in the draft submission")
    if submit and submission:
        try:
            client.patch_json(f"/v1/reviewSubmissions/{submission}", body("reviewSubmissions", ident=submission, attributes={"submitted": True}))
        except Exception as exc:  # noqa: BLE001
            if type(exc).__name__ != "ASCError":
                raise
            print(f"  submit failed: {exc}")
            for detail in associated_errors(getattr(exc, "body", None)):
                print(f"  associated: {detail}")
            return 1
        print("  SENT TO APP REVIEW")
    if submission:
        _status, submitted = client.get_json(f"/v1/reviewSubmissions/{submission}")
        sub_attrs = ((submitted or {}).get("data") or {}).get("attributes") or {}
        print(f"  reviewSubmission {submission}: state={sub_attrs.get('state')} submitted={sub_attrs.get('submitted')}")
    _status, latest = client.get_json(f"/v1/appStoreVersions/{version['id']}")
    attrs = ((latest or {}).get("data") or {}).get("attributes") or {}
    print(f"  version state: {attrs.get('appStoreState')} release={attrs.get('releaseType')}")
    attached = optional(client, f"/v1/appStoreVersions/{version['id']}/build")
    print(f"  attached build: {(attached or {}).get('attributes', {}).get('version')}")
    return 0
