#!/usr/bin/env python3
"""Read-only launch check: what App Store Connect still needs before Hammer! can be submitted.

Workflow logs are public, so contact details are reported as set / missing, never printed.
"""

from __future__ import annotations

import json
from typing import Any, Optional

import asc_presubmission as presub
import sync_app_store_connect as sync


def _get(client: sync.ASCClient, path: str, params: Optional[dict[str, Any]] = None) -> dict[str, Any]:
    """GET that answers {} when Apple has nothing there, and names any other refusal."""
    status, body = client.get_json(path, params=params, allow_statuses={400, 403, 404, 409})
    if status >= 400:
        if status != 404:
            print(f"  (could not read {path.split('?')[0].split('/')[-1]}: {status} {sync.format_apple_errors(body)[:200]})")
        return {}
    return body or {}


def _attrs(body: dict[str, Any]) -> dict[str, Any]:
    data = body.get("data")
    return (data.get("attributes") or {}) if isinstance(data, dict) else {}


def _list(client: sync.ASCClient, path: str, params: Optional[dict[str, Any]] = None) -> list[dict[str, Any]]:
    data = _get(client, path, params).get("data")
    return data if isinstance(data, list) else ([data] if data else [])


def _filled(value: Any) -> str:
    return "set" if value not in (None, "", []) else "MISSING"


def _probe(client: sync.ASCClient, path: str, params: Optional[dict[str, Any]] = None) -> tuple[int, Any]:
    """GET that keeps Apple's status and error text, including refusals."""
    return client.get_json(path, params=params, allow_statuses={400, 401, 403, 404, 409})


def run_audit(client: sync.ASCClient, app_id: str) -> int:
    client.dry_run = True  # Nothing below writes; this makes sure of it.

    print("\n== App")
    app = _attrs(_get(client, f"/v1/apps/{app_id}"))
    print(f"  contentRightsDeclaration: {app.get('contentRightsDeclaration')}")
    print(f"  primaryLocale: {app.get('primaryLocale')}")

    info = sync.find_editable_app_info(client, app_id)
    if info:
        body = _get(client, f"/v1/appInfos/{info['id']}", {"include": "primaryCategory,secondaryCategory,primarySubcategoryOne,primarySubcategoryTwo"})
        for name, rel in ((body.get("data") or {}).get("relationships") or {}).items():
            if "ategory" in name:
                print(f"  {name}: {((rel or {}).get('data') or {}).get('id')}")

    print("\n== Versions")
    for item in _list(client, f"/v1/apps/{app_id}/appStoreVersions", {"limit": "10"}):
        a = item["attributes"]
        print(f"  {a.get('versionString')} {a.get('platform')} {a.get('appStoreState')} release={a.get('releaseType')} copyright={_filled(a.get('copyright'))}")

    version = presub.find_editable_app_store_version(client, app_id)
    if version:
        vid = version["id"]
        build = _attrs(_get(client, f"/v1/appStoreVersions/{vid}/build"))
        print(f"  attached build: {build.get('version')}")
        for loc in _list(client, f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations"):
            a = loc["attributes"]
            print(f"  [{a.get('locale')}] keywords={a.get('keywords')!r} whatsNew={_filled(a.get('whatsNew'))}")
            print(f"  [{a.get('locale')}] promotionalText={a.get('promotionalText')!r}")
            print(f"  [{a.get('locale')}] description={a.get('description')!r}")
            for shots in _list(client, f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets"):
                files = _list(client, f"/v1/appScreenshotSets/{shots['id']}/appScreenshots")
                states = [((f["attributes"].get("assetDeliveryState") or {}).get("state")) for f in files]
                print(f"  screenshots {shots['attributes'].get('screenshotDisplayType')}: {states}")
        review = _attrs(_get(client, f"/v1/appStoreVersions/{vid}/appStoreReviewDetail"))
        for field in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail", "notes"):
            print(f"  review {field}: {_filled(review.get(field))}")
        print(f"  review demoAccountRequired: {review.get('demoAccountRequired')}")
        print(f"  Game Center on this version: {_attrs(_get(client, f'/v1/appStoreVersions/{vid}/gameCenterAppVersion')) or 'MISSING'}")

    print("\n== Builds")
    for item in _list(client, "/v1/builds", {"filter[app]": app_id, "sort": "-uploadedDate", "limit": "6"}):
        a = item["attributes"]
        print(f"  {a.get('version')} {a.get('processingState')} expired={a.get('expired')} encryption={a.get('usesNonExemptEncryption')}")

    print("\n== In-app purchases")
    for pid, iap in sorted(sync.fetch_existing_iaps(client, app_id).items()):
        shot = _attrs(_get(client, f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot"))
        state = (shot.get("assetDeliveryState") or {}).get("state")
        a = iap["attributes"]
        sold = _get(client, f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseAvailability").get("data") or {}
        places = _list(client, f"/v1/inAppPurchaseAvailabilities/{sold['id']}/availableTerritories", {"limit": "200"}) if sold else []
        print(f"  {pid}: {a.get('state')} territories={len(places)} reviewScreenshot={state or 'MISSING'} reviewNote={_filled(a.get('reviewNote'))}")

    print("\n== Game Center")
    detail = (_get(client, f"/v1/apps/{app_id}/gameCenterDetail").get("data") or {}).get("id")
    if detail:
        for kind, image in (("Leaderboard", "gameCenterLeaderboardImage"), ("Achievement", "gameCenterAchievementImage")):
            releases = _list(client, f"/v1/gameCenterDetails/{detail}/{kind.lower()}Releases", {"limit": "50"})
            print(f"  {kind.lower()} releases: {[(r['attributes'] or {}).get('live') for r in releases]}")
            for item in _list(client, f"/v1/gameCenterDetails/{detail}/gameCenter{kind}s", {"limit": "50"}):
                pictures = [
                    ((_attrs(_get(client, f"/v1/gameCenter{kind}Localizations/{loc['id']}/{image}")).get("assetDeliveryState") or {}).get("state"))
                    for loc in _list(client, f"/v1/gameCenter{kind}s/{item['id']}/localizations")
                ]
                print(f"  {item['attributes'].get('vendorIdentifier')}: images={pictures}")

    print("\n== Review submissions")
    for item in _list(client, "/v1/reviewSubmissions", {"filter[app]": app_id, "limit": "10"}):
        print(f"  {item['attributes'].get('platform')} {item['attributes'].get('state')}")

    print("\n== Age rating, price, availability")
    info = info or sync.find_editable_app_info(client, app_id)
    if info:
        status, body = _probe(client, f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
        rating = ((body or {}).get("data") or {}).get("attributes") or {}
        matches = presub.age_rating_matches(rating, presub.AGE_RATING_ATTRIBUTES) if rating else False
        print(f"  ageRatingDeclaration: {status} matchesHonestAnswers={matches} keys={sorted(rating)[:12]}")
    else:
        print("  ageRatingDeclaration: no editable App Info")
    price = presub.sync_free_price(client, app_id)
    print(f"  pricing: {price.status}: {price.detail}")
    availability = presub.sync_availability_exclude_eu(client, app_id)
    print(f"  availability: {availability.status}: {availability.detail}")

    print("\n== App Privacy / agreements")
    for path in (
        f"/v1/apps/{app_id}/dataUsagePublishState",
        f"/v1/apps/{app_id}/dataUsages",
        f"/v1/apps/{app_id}/appDataUsagesPublishState",
    ):
        status, body = _probe(client, path)
        if status >= 400:
            print(f"  {path}: {status} {sync.format_apple_errors(body)[:400]}")
        else:
            data = (body or {}).get("data")
            print(f"  {path}: {status} {json.dumps(data, sort_keys=True)[:800]}")
    print("  Paid Apps agreement: no public App Store Connect API status endpoint")
    iap_states = sorted({(iap.get("attributes") or {}).get("state") for iap in sync.fetch_existing_iaps(client, app_id).values()})
    print(f"  IAP states as agreement proxy: {iap_states}")
    return 0
