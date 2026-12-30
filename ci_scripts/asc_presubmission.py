#!/usr/bin/env python3
"""App Store Connect pre-submission helpers for Hammer!

Idempotent steps for name/subtitle verification, privacy/support URLs,
age rating, EU-excluded availability, Free price, iCloud KVS capability,
and App Store screenshot upload.

Imported by sync_app_store_connect.py. Never logs secret values.
"""

from __future__ import annotations

import hashlib
import os
import struct
from pathlib import Path
from typing import Any, Optional

# Re-use types/helpers from the main sync module when available.
import sync_app_store_connect as sync

# Public URLs — prefer GitHub Pages; fall back to stable blob URLs.
PAGES_BASE = os.environ.get(
    "SITE_BASE_URL", "https://nikuhluss.github.io/Hammer-Nail"
).rstrip("/")
# GitHub renders .md blobs as readable pages (.html blobs show raw source).
REPO_URL = "https://github.com/nikuhluss/Hammer-Nail"
BLOB_PRIVACY = f"{REPO_URL}/blob/main/site/privacy.md"
BLOB_SUPPORT = f"{REPO_URL}/blob/main/site/support.md"

PRIVACY_POLICY_URL = f"{PAGES_BASE}/privacy.html"
SUPPORT_URL = f"{PAGES_BASE}/support.html"
MARKETING_URL = f"{PAGES_BASE}/"

# EU DSA: owner is not registering as an EU trader — exclude all 27 member states.
EU_TERRITORY_CODES = frozenset(
    {
        "AUT",
        "BEL",
        "BGR",
        "HRV",
        "CYP",
        "CZE",
        "DNK",
        "EST",
        "FIN",
        "FRA",
        "DEU",
        "GRC",
        "HUN",
        "IRL",
        "ITA",
        "LVA",
        "LTU",
        "LUX",
        "MLT",
        "NLD",
        "POL",
        "PRT",
        "ROU",
        "SVK",
        "SVN",
        "ESP",
        "SWE",
    }
)

# Keep availableInNewTerritories OFF so future storefronts (including any new EU
# members Apple adds) do not auto-enable and reintroduce DSA trader obligations.
AVAILABLE_IN_NEW_TERRITORIES = False

# Honest age-rating answers → expected 4+ with In-App Purchases badge (IAP is
# separate from the age questionnaire; content answers are all NONE / false).
AGE_RATING_ATTRIBUTES: dict[str, Any] = {
    "alcoholTobaccoOrDrugUseOrReferences": "NONE",
    "contests": "NONE",
    "gambling": False,
    "gamblingSimulated": "NONE",
    "gunsOrOtherWeapons": "NONE",
    "horrorOrFearThemes": "NONE",
    "matureOrSuggestiveThemes": "NONE",
    "medicalOrTreatmentInformation": "NONE",
    "profanityOrCrudeHumor": "NONE",
    "sexualContentGraphicAndNudity": "NONE",
    "sexualContentOrNudity": "NONE",
    "violenceCartoonOrFantasy": "NONE",
    "violenceRealistic": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    "unrestrictedWebAccess": False,
    "gamblingAndContests": False,  # legacy alias ignored if rejected
    "advertising": False,
    "messagingAndChat": False,
    "userGeneratedContent": False,
    "healthOrWellnessTopics": False,
    "parentalControls": False,
    "ageAssurance": False,
    "lootBox": False,
    "socialMedia": False,
    "sharedLocation": False,
    "datingAndRelationships": False,
}

# 6.9" iPhone uploads into APP_IPHONE_67; 13" iPad into APP_IPAD_PRO_3GEN_129.
SCREENSHOT_SETS = {
    "iphone69": "APP_IPHONE_67",
    "ipad13": "APP_IPAD_PRO_3GEN_129",
}

# Portrait sizes Apple takes for each set. Anything else fails processing.
SCREENSHOT_SIZES = {
    "iphone69": {(1320, 2868), (1290, 2796), (1260, 2736)},
    "ipad13": {(2064, 2752), (2048, 2732)},
}

DEFAULT_SCREENSHOTS_DIR = sync.ROOT / "ci_scripts" / "asc_screenshots"
EDITABLE_VERSION_STATES = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "REJECTED",
    "METADATA_REJECTED",
    "INVALID_BINARY",
}


def site_urls(*, pages_live: bool = True) -> dict[str, str]:
    """Return Pages URLs when the site is live, otherwise public GitHub URLs."""
    return {
        "privacy": PRIVACY_POLICY_URL if pages_live else BLOB_PRIVACY,
        "support": SUPPORT_URL if pages_live else BLOB_SUPPORT,
        "marketing": MARKETING_URL if pages_live else REPO_URL,
        "privacy_blob_fallback": BLOB_PRIVACY,
        "support_blob_fallback": BLOB_SUPPORT,
    }


def pages_site_is_live() -> bool:
    """Probe the Pages site anonymously (never sends ASC credentials).

    Only a 404 selects the fallback. Any other failure raises, so a transient
    outage does not rewrite the listing URLs.
    """
    for url in (PRIVACY_POLICY_URL, SUPPORT_URL, MARKETING_URL):
        response = sync.requests.get(url, timeout=30)
        if response.status_code == 404:
            return False
        if response.status_code != 200:
            raise RuntimeError(
                f"Could not check {url} (HTTP {response.status_code}); URLs left unchanged"
            )
    return True


def desired_available_territories(all_codes: list[str]) -> set[str]:
    return {c for c in all_codes if c not in EU_TERRITORY_CODES}


def age_rating_matches(current: dict[str, Any], desired: dict[str, Any]) -> bool:
    """Compare only keys present in desired; ignore unknown Apple-added fields."""
    for key, want in desired.items():
        if key not in current:
            # Attribute may be new/old — skip keys Apple doesn't return yet.
            continue
        got = current.get(key)
        if isinstance(want, bool):
            if bool(got) != want:
                return False
        elif str(got or "").upper() != str(want).upper():
            return False
    return True


def build_age_rating_patch(declaration_id: str, attributes: dict[str, Any]) -> dict[str, Any]:
    # Drop legacy aliases that may 422 on newer API versions.
    attrs = {k: v for k, v in attributes.items() if k != "gamblingAndContests"}
    return {
        "data": {
            "type": "ageRatingDeclarations",
            "id": declaration_id,
            "attributes": attrs,
        }
    }


def build_availability_payload(
    app_id: str,
    territory_codes: list[str],
    *,
    excluded_codes: tuple[str, ...] | list[str] = (),
    available_in_new: bool = AVAILABLE_IN_NEW_TERRITORIES,
) -> dict[str, Any]:
    """Apple requires every territory in the create request; exclude with available=false."""
    linkage = []
    included = []
    excluded = set(excluded_codes)
    for code in [*territory_codes, *excluded_codes]:
        local_id = f"${{{code}}}"
        linkage.append({"type": "territoryAvailabilities", "id": local_id})
        included.append(
            {
                "type": "territoryAvailabilities",
                "id": local_id,
                "attributes": {"available": code not in excluded},
                "relationships": {
                    "territory": {"data": {"type": "territories", "id": code}}
                },
            }
        )
    return {
        "data": {
            "type": "appAvailabilities",
            "attributes": {"availableInNewTerritories": available_in_new},
            "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "territoryAvailabilities": {"data": linkage},
            },
        },
        "included": included,
    }


def build_icloud_capability_payload(bundle_id_resource: str) -> dict[str, Any]:
    """Enable ICLOUD with Xcode 6+ compatible setting (covers KVS + CloudKit option)."""
    return {
        "data": {
            "type": "bundleIdCapabilities",
            "attributes": {
                "capabilityType": "ICLOUD",
                "settings": [
                    {
                        "key": "ICLOUD_VERSION",
                        "options": [{"key": "XCODE_6"}],
                    }
                ],
            },
            "relationships": {
                "bundleId": {
                    "data": {"type": "bundleIds", "id": bundle_id_resource}
                }
            },
        }
    }


def build_localization_url_patch(
    localization_id: str,
    *,
    privacy_url: Optional[str] = None,
    support_url: Optional[str] = None,
    marketing_url: Optional[str] = None,
    resource_type: str,
) -> dict[str, Any]:
    attributes: dict[str, Any] = {}
    if privacy_url is not None:
        attributes["privacyPolicyUrl"] = privacy_url
    if support_url is not None:
        attributes["supportUrl"] = support_url
    if marketing_url is not None:
        attributes["marketingUrl"] = marketing_url
    return {
        "data": {
            "type": resource_type,
            "id": localization_id,
            "attributes": attributes,
        }
    }


def verify_name_subtitle(
    client: sync.ASCClient, app_id: str
) -> sync.ItemResult:
    """Read-only check of en-US App Info name/subtitle vs expected constants."""
    key = "verify.name-subtitle"
    try:
        infos = client.paginate(f"/v1/apps/{app_id}/appInfos", params={"limit": "50"})
        if not infos:
            return sync.ItemResult(key, "skipped", "No appInfos returned")

        lines: list[str] = []
        match_any = False
        editable = None
        for info in infos:
            state = (info.get("attributes") or {}).get("state", "?")
            info_id = info["id"]
            locs = client.paginate(
                f"/v1/appInfos/{info_id}/appInfoLocalizations",
                params={"limit": "50"},
            )
            en = next(
                (
                    loc
                    for loc in locs
                    if (loc.get("attributes") or {}).get("locale") == sync.LOCALE
                ),
                None,
            )
            if en is None:
                lines.append(f"App Info {info_id} ({state}): no en-US localization")
                continue
            attrs = en.get("attributes") or {}
            name = (attrs.get("name") or "").strip()
            subtitle = (attrs.get("subtitle") or "").strip()
            ok = name == sync.APP_STORE_NAME and subtitle == sync.APP_STORE_SUBTITLE
            match_any = match_any or ok
            mark = "MATCH" if ok else "MISMATCH"
            lines.append(
                f"App Info {info_id} ({state}): {mark} "
                f"name={name!r} subtitle={subtitle!r}"
            )
            if state in sync.APP_INFO_EDITABLE_STATES:
                editable = state

        expected = (
            f"Expected name={sync.APP_STORE_NAME!r} "
            f"subtitle={sync.APP_STORE_SUBTITLE!r}"
        )
        detail = expected + " | " + " || ".join(lines)
        if editable is None and not match_any:
            detail += (
                " | No editable App Info (need PREPARE_FOR_SUBMISSION) "
                "and live values differ — open a version in ASC to edit."
            )
            print(f"  note: {detail}")
            return sync.ItemResult(key, "mismatch", detail)
        if match_any:
            return sync.ItemResult(key, "ok", detail)
        return sync.ItemResult(key, "mismatch", detail)
    except sync.ASCError as exc:
        return sync.ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def find_editable_app_store_version(
    client: sync.ASCClient, app_id: str
) -> Optional[dict[str, Any]]:
    versions = client.paginate(
        f"/v1/apps/{app_id}/appStoreVersions",
        params={
            "filter[platform]": "IOS",
            "limit": "20",
        },
    )
    for version in versions:
        attrs = version.get("attributes") or {}
        state = attrs.get("appStoreState") or attrs.get("appVersionState") or ""
        if state in EDITABLE_VERSION_STATES or "PREPARE" in str(state):
            return version
    return None


def find_version_localization(
    client: sync.ASCClient, version_id: str
) -> Optional[dict[str, Any]]:
    locs = client.paginate(
        f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations",
        params={"limit": "50"},
    )
    return next(
        (
            loc
            for loc in locs
            if (loc.get("attributes") or {}).get("locale") == sync.LOCALE
        ),
        None,
    )


def sync_listing_urls(client: sync.ASCClient, app_id: str) -> list[sync.ItemResult]:
    """Set privacyPolicyUrl on appInfoLocalizations and support/marketing on version locs."""
    try:
        pages_live = pages_site_is_live()
    except Exception as exc:  # noqa: BLE001
        return [sync.ItemResult("urls", "error", f"{type(exc).__name__}: {exc}")]
    if not pages_live:
        print(f"  note: {PAGES_BASE} is not live (404); using public GitHub fallback URLs")
    urls = site_urls(pages_live=pages_live)
    results: list[sync.ItemResult] = []

    # App Info privacy URL
    key_privacy = "urls.privacyPolicy"
    try:
        app_info = sync.find_editable_app_info(client, app_id)
        if app_info is None:
            msg = (
                "No editable App Info — cannot set privacyPolicyUrl via API. "
                f"Manual: set privacy URL to {urls['privacy']} "
                f"(blob fallback {urls['privacy_blob_fallback']})."
            )
            print(f"  note: {msg}")
            results.append(sync.ItemResult(key_privacy, "skipped", msg))
        else:
            info_id = app_info["id"]
            locs = client.paginate(
                f"/v1/appInfos/{info_id}/appInfoLocalizations",
                params={"limit": "50"},
            )
            en = next(
                (
                    loc
                    for loc in locs
                    if (loc.get("attributes") or {}).get("locale") == sync.LOCALE
                ),
                None,
            )
            if en is None:
                results.append(
                    sync.ItemResult(
                        key_privacy,
                        "skipped",
                        "No en-US appInfoLocalization to attach privacyPolicyUrl",
                    )
                )
            else:
                current = (en.get("attributes") or {}).get("privacyPolicyUrl") or ""
                if current.rstrip("/") == urls["privacy"].rstrip("/"):
                    results.append(
                        sync.ItemResult(
                            key_privacy, "ok", f"privacyPolicyUrl already {urls['privacy']}"
                        )
                    )
                else:
                    client.patch_json(
                        f"/v1/appInfoLocalizations/{en['id']}",
                        build_localization_url_patch(
                            en["id"],
                            privacy_url=urls["privacy"],
                            resource_type="appInfoLocalizations",
                        ),
                    )
                    status = "would-update" if client.dry_run else "updated"
                    results.append(
                        sync.ItemResult(
                            key_privacy,
                            status,
                            f"{current!r} → {urls['privacy']}",
                        )
                    )
    except sync.ASCError as exc:
        results.append(sync.ItemResult(key_privacy, "error", str(exc)))
    except Exception as exc:  # noqa: BLE001
        results.append(sync.ItemResult(key_privacy, "error", f"{type(exc).__name__}: {exc}"))

    # Version support + marketing URLs
    key_support = "urls.support-marketing"
    try:
        version = find_editable_app_store_version(client, app_id)
        if version is None:
            msg = (
                "No editable iOS App Store version — cannot set supportUrl/marketingUrl. "
                f"Manual: support={urls['support']} marketing={urls['marketing']}"
            )
            print(f"  note: {msg}")
            results.append(sync.ItemResult(key_support, "skipped", msg))
            return results

        loc = find_version_localization(client, version["id"])
        if loc is None:
            # Create en-US localization with URLs.
            payload = {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "attributes": {
                        "locale": sync.LOCALE,
                        "supportUrl": urls["support"],
                        "marketingUrl": urls["marketing"],
                    },
                    "relationships": {
                        "appStoreVersion": {
                            "data": {
                                "type": "appStoreVersions",
                                "id": version["id"],
                            }
                        }
                    },
                }
            }
            client.post_json("/v1/appStoreVersionLocalizations", payload)
            status = "would-create" if client.dry_run else "created"
            results.append(
                sync.ItemResult(
                    key_support,
                    status,
                    f"en-US support={urls['support']} marketing={urls['marketing']}",
                )
            )
            return results

        attrs = loc.get("attributes") or {}
        cur_support = (attrs.get("supportUrl") or "").rstrip("/")
        cur_marketing = (attrs.get("marketingUrl") or "").rstrip("/")
        want_s = urls["support"].rstrip("/")
        want_m = urls["marketing"].rstrip("/")
        if cur_support == want_s and cur_marketing == want_m:
            results.append(
                sync.ItemResult(
                    key_support,
                    "ok",
                    f"support/marketing already set on version {version['id']}",
                )
            )
        else:
            client.patch_json(
                f"/v1/appStoreVersionLocalizations/{loc['id']}",
                build_localization_url_patch(
                    loc["id"],
                    support_url=urls["support"],
                    marketing_url=urls["marketing"],
                    resource_type="appStoreVersionLocalizations",
                ),
            )
            status = "would-update" if client.dry_run else "updated"
            results.append(
                sync.ItemResult(
                    key_support,
                    status,
                    f"support {cur_support!r}→{want_s} marketing {cur_marketing!r}→{want_m}",
                )
            )
    except sync.ASCError as exc:
        results.append(sync.ItemResult(key_support, "error", str(exc)))
    except Exception as exc:  # noqa: BLE001
        results.append(sync.ItemResult(key_support, "error", f"{type(exc).__name__}: {exc}"))

    return results


def sync_age_rating(client: sync.ASCClient, app_id: str) -> sync.ItemResult:
    key = "age-rating"
    try:
        app_info = sync.find_editable_app_info(client, app_id)
        if app_info is None:
            # Still try to read any appInfo's declaration for reporting.
            infos = client.paginate(f"/v1/apps/{app_id}/appInfos", params={"limit": "10"})
            states = [
                (i.get("attributes") or {}).get("state", "?") for i in infos
            ]
            msg = (
                "No editable App Info — cannot PATCH ageRatingDeclaration. "
                f"App Info states={states}. Open Prepare for Submission, then re-run. "
                "Documented answers are in docs/app-store-submission.md (expect 4+)."
            )
            print(f"  note: {msg}")
            return sync.ItemResult(key, "skipped", msg)

        info_id = app_info["id"]
        status, body = client.get_json(
            f"/v1/appInfos/{info_id}/ageRatingDeclaration",
            allow_statuses={404},
        )
        if status == 404 or not (body or {}).get("data"):
            return sync.ItemResult(
                key, "error", f"No ageRatingDeclaration on App Info {info_id}"
            )

        declaration = body["data"]
        decl_id = declaration["id"]
        current = declaration.get("attributes") or {}
        if age_rating_matches(current, AGE_RATING_ATTRIBUTES):
            return sync.ItemResult(
                key,
                "ok",
                f"Age rating already matches honest 4+ answers on {decl_id}",
            )

        payload = build_age_rating_patch(decl_id, AGE_RATING_ATTRIBUTES)
        try:
            client.patch_json(f"/v1/ageRatingDeclarations/{decl_id}", payload)
        except sync.ASCError as exc:
            # Retry without attributes Apple rejects (unknown keys).
            if exc.status in {400, 409, 422}:
                core_keys = {
                    "alcoholTobaccoOrDrugUseOrReferences",
                    "contests",
                    "gambling",
                    "gamblingSimulated",
                    "gunsOrOtherWeapons",
                    "horrorOrFearThemes",
                    "matureOrSuggestiveThemes",
                    "medicalOrTreatmentInformation",
                    "profanityOrCrudeHumor",
                    "sexualContentGraphicAndNudity",
                    "sexualContentOrNudity",
                    "violenceCartoonOrFantasy",
                    "violenceRealistic",
                    "violenceRealisticProlongedGraphicOrSadistic",
                    "unrestrictedWebAccess",
                    "advertising",
                    "messagingAndChat",
                    "userGeneratedContent",
                }
                slim = {
                    k: v
                    for k, v in AGE_RATING_ATTRIBUTES.items()
                    if k in current or k in core_keys
                }
                client.patch_json(
                    f"/v1/ageRatingDeclarations/{decl_id}",
                    build_age_rating_patch(decl_id, slim),
                )
            else:
                raise

        status_name = "would-update" if client.dry_run else "updated"
        return sync.ItemResult(
            key,
            status_name,
            "Patched age rating to honest NONE/false answers (expect 4+; IAP badge separate)",
        )
    except sync.ASCError as exc:
        return sync.ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def sync_availability_exclude_eu(client: sync.ASCClient, app_id: str) -> sync.ItemResult:
    key = "availability.exclude-eu"
    try:
        territories = client.paginate("/v1/territories", params={"limit": "200"})
        all_codes = [t["id"] for t in territories if t.get("id")]
        desired = sorted(desired_available_territories(all_codes))

        status, body = client.get_json(
            f"/v1/apps/{app_id}/appAvailabilityV2",
            allow_statuses={404},
        )
        if status == 200 and (body or {}).get("data"):
            avail = body["data"]
            # Relationship may be object or included list depending on API version.
            avail_id = avail["id"] if isinstance(avail, dict) else avail[0]["id"]
            attrs = (
                avail.get("attributes")
                if isinstance(avail, dict)
                else (avail[0].get("attributes") or {})
            ) or {}
            new_flag = bool(attrs.get("availableInNewTerritories"))
            terrs = client.paginate(
                f"/v2/appAvailabilities/{avail_id}/territoryAvailabilities",
                params={"limit": "200", "include": "territory"},
            )
            currently_on = set()
            for item in terrs:
                if not (item.get("attributes") or {}).get("available"):
                    continue
                # Prefer included relationship id
                rel = (
                    ((item.get("relationships") or {}).get("territory") or {}).get("data")
                    or {}
                )
                code = rel.get("id")
                if code:
                    currently_on.add(code)

            if currently_on == set(desired) and new_flag == AVAILABLE_IN_NEW_TERRITORIES:
                return sync.ItemResult(
                    key,
                    "ok",
                    f"{len(desired)} territories available (EU excluded), "
                    f"availableInNewTerritories={AVAILABLE_IN_NEW_TERRITORIES}",
                )

        payload = build_availability_payload(
            app_id,
            desired,
            excluded_codes=sorted(c for c in all_codes if c in EU_TERRITORY_CODES),
            available_in_new=AVAILABLE_IN_NEW_TERRITORIES,
        )
        client.post_json("/v2/appAvailabilities", payload)
        status_name = "would-update" if client.dry_run else "updated"
        return sync.ItemResult(
            key,
            status_name,
            f"Set availability to {len(desired)} non-EU territories; "
            f"availableInNewTerritories={AVAILABLE_IN_NEW_TERRITORIES}; "
            f"excluded EU={sorted(EU_TERRITORY_CODES)}",
        )
    except sync.ASCError as exc:
        return sync.ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def _is_free_price(price: Any) -> bool:
    try:
        return float(price) == 0
    except (TypeError, ValueError):
        return False


def existing_price_result(
    client: sync.ASCClient, schedule_id: str
) -> Optional[sync.ItemResult]:
    """Report a configured price, or return None when no price has been set.

    Apple returns a synthetic appPriceSchedule even for apps that were never
    priced; in that case manualPrices is 404 or empty.
    """
    key = "pricing.free"
    status, body = client.get_json(
        f"/v1/appPriceSchedules/{schedule_id}/manualPrices",
        params={"include": "appPricePoint", "limit": "200"},
        allow_statuses={404},
    )
    if status == 404 or not (body or {}).get("data"):
        return None

    prices = [
        str((item.get("attributes") or {}).get("customerPrice"))
        for item in body.get("included") or []
        if item.get("type") == "appPricePoints"
    ]
    if not prices:
        return sync.ItemResult(
            key, "mismatch", "App price schedule exists but its price could not be read; left unchanged"
        )
    if all(_is_free_price(price) for price in prices):
        return sync.ItemResult(key, "ok", "App price is already Free (customerPrice=0)")
    return sync.ItemResult(
        key,
        "mismatch",
        f"Existing app price schedule is not Free (customerPrice={', '.join(prices)}); left unchanged",
    )


def sync_free_price(client: sync.ASCClient, app_id: str) -> sync.ItemResult:
    key = "pricing.free"
    try:
        status, body = client.get_json(
            f"/v1/apps/{app_id}/appPriceSchedule",
            allow_statuses={404},
        )
        if status == 200 and (body or {}).get("data"):
            existing = existing_price_result(client, body["data"]["id"])
            if existing is not None:
                return existing

        points = client.paginate(
            f"/v1/apps/{app_id}/appPricePoints",
            params={"filter[territory]": "USA", "limit": "200"},
        )
        free_id = None
        for point in points:
            if _is_free_price((point.get("attributes") or {}).get("customerPrice")):
                free_id = point["id"]
                break
        if free_id is None:
            return sync.ItemResult(
                key,
                "error",
                "No USA free (0.0) appPricePoint found — set Free price manually in ASC",
            )

        payload = {
            "data": {
                "type": "appPriceSchedules",
                "relationships": {
                    "app": {"data": {"type": "apps", "id": app_id}},
                    "baseTerritory": {
                        "data": {"type": "territories", "id": "USA"}
                    },
                    "manualPrices": {
                        "data": [{"type": "appPrices", "id": "${price1}"}]
                    },
                },
            },
            "included": [
                {
                    "type": "appPrices",
                    "id": "${price1}",
                    "attributes": {"startDate": None},
                    "relationships": {
                        "appPricePoint": {
                            "data": {"type": "appPricePoints", "id": free_id}
                        }
                    },
                }
            ],
        }
        client.post_json("/v1/appPriceSchedules", payload)
        status_name = "would-create" if client.dry_run else "created"
        return sync.ItemResult(key, status_name, "Set app price schedule to Free (USA base)")
    except sync.ASCError as exc:
        return sync.ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def sync_icloud_capability(client: sync.ASCClient) -> sync.ItemResult:
    key = "capability.icloud-kvs"
    try:
        bundles = client.paginate(
            "/v1/bundleIds",
            params={"filter[identifier]": sync.BUNDLE_ID, "limit": "5"},
        )
        if not bundles:
            return sync.ItemResult(
                key, "error", f"Bundle ID {sync.BUNDLE_ID} not found in ASC"
            )
        bundle_resource = bundles[0]
        bundle_id = bundle_resource["id"]
        # This relationship rejects the `limit` parameter with HTTP 400.
        caps = client.paginate(f"/v1/bundleIds/{bundle_id}/bundleIdCapabilities")
        icloud = next(
            (
                c
                for c in caps
                if (c.get("attributes") or {}).get("capabilityType") == "ICLOUD"
            ),
            None,
        )
        before = "enabled" if icloud else "missing"
        if icloud is not None:
            settings = (icloud.get("attributes") or {}).get("settings") or []
            return sync.ItemResult(
                key,
                "ok",
                f"ICLOUD already enabled on {sync.BUNDLE_ID} "
                f"(before={before}, settings={settings!r}). "
                "Entitlement com.apple.developer.ubiquity-kvstore-identifier present in project.",
            )

        client.post_json(
            "/v1/bundleIdCapabilities",
            build_icloud_capability_payload(bundle_id),
        )
        status_name = "would-create" if client.dry_run else "created"
        return sync.ItemResult(
            key,
            status_name,
            f"Enabled ICLOUD (XCODE_6) on {sync.BUNDLE_ID} "
            f"(before={before} → after=enabled). "
            "Project entitlement already has ubiquity-kvstore-identifier.",
        )
    except sync.ASCError as exc:
        return sync.ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def _list_local_screenshots(directory: Path) -> list[Path]:
    if not directory.is_dir():
        return []
    files = sorted(directory.glob("*.png"))
    return files


def screenshot_size_problems(folder: str, files: list[Path]) -> list[str]:
    """Files Apple would reject for this set, each with its real size."""
    allowed = SCREENSHOT_SIZES[folder]
    problems = []
    for path in files:
        head = path.read_bytes()[:24]
        if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR" or len(head) < 24:
            problems.append(f"{path.name} is not a PNG")
            continue
        size = struct.unpack(">II", head[16:24])
        if size not in allowed:
            problems.append(f"{path.name} is {size[0]}x{size[1]}")
    return problems


def _finish_screenshot_upload(
    client: sync.ASCClient,
    reserved: Any,
    file_bytes: bytes,
    checksum: str,
) -> str:
    """PUT bytes to uploadOperations, commit appScreenshots, poll briefly."""
    image = reserved["data"]
    shot_id = image["id"]
    path = f"/v1/appScreenshots/{shot_id}"
    operations = (image.get("attributes") or {}).get("uploadOperations") or []
    if not operations:
        raise sync.ASCError(
            "appScreenshots reservation returned no uploadOperations", body=reserved
        )
    sync.execute_upload_operations(client, operations, file_bytes)
    client.patch_json(
        path,
        {
            "data": {
                "type": "appScreenshots",
                "id": shot_id,
                "attributes": {
                    "uploaded": True,
                    "sourceFileChecksum": checksum,
                },
            }
        },
    )
    state = ""
    for attempt in range(sync.IMAGE_POLL_ATTEMPTS):
        if attempt:
            import time

            time.sleep(sync.IMAGE_POLL_DELAY_SECONDS)
        _status, body = client.get_json(path)
        state = sync.image_state((body or {}).get("data") or {})
        if state == "FAILED":
            raise sync.ASCError(f"Screenshot processing failed for {path}", body=body)
        if state not in sync.IMAGE_PENDING_STATES:
            break
    return state or "UNKNOWN"


def sync_screenshots(
    client: sync.ASCClient,
    app_id: str,
    screenshots_dir: Path = DEFAULT_SCREENSHOTS_DIR,
) -> list[sync.ItemResult]:
    """Replace en-US screenshot sets for iPhone 6.9\" and iPad 13\" from local PNGs."""
    results: list[sync.ItemResult] = []
    version = find_editable_app_store_version(client, app_id)
    if version is None:
        msg = (
            "No editable App Store version — skip screenshot upload. "
            f"Place PNGs under {screenshots_dir}/{{iphone69,ipad13}}/ and re-run."
        )
        print(f"  note: {msg}")
        return [sync.ItemResult("screenshots", "skipped", msg)]

    loc = find_version_localization(client, version["id"])
    if loc is None:
        return [
            sync.ItemResult(
                "screenshots",
                "skipped",
                "No en-US appStoreVersionLocalization for screenshot sets",
            )
        ]
    loc_id = loc["id"]

    for folder, display_type in SCREENSHOT_SETS.items():
        key = f"screenshots.{folder}"
        try:
            local_files = _list_local_screenshots(screenshots_dir / folder)
            if not local_files:
                results.append(
                    sync.ItemResult(
                        key,
                        "skipped",
                        f"No PNGs in {screenshots_dir / folder} — run capture_asc_screenshots.sh",
                    )
                )
                continue

            # Check before the delete below, so a bad file never empties the listing.
            problems = screenshot_size_problems(folder, local_files[:10])
            if problems:
                wanted = " or ".join(f"{w}x{h}" for w, h in sorted(SCREENSHOT_SIZES[folder]))
                results.append(
                    sync.ItemResult(
                        key,
                        "error",
                        f"Kept the current screenshots: {'; '.join(problems)} (need {wanted})",
                    )
                )
                continue

            sets = client.paginate(
                f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets",
                params={"limit": "50"},
            )
            existing_set = next(
                (
                    s
                    for s in sets
                    if (s.get("attributes") or {}).get("screenshotDisplayType")
                    == display_type
                ),
                None,
            )
            if existing_set is None:
                created = client.post_json(
                    "/v1/appScreenshotSets",
                    {
                        "data": {
                            "type": "appScreenshotSets",
                            "attributes": {"screenshotDisplayType": display_type},
                            "relationships": {
                                "appStoreVersionLocalization": {
                                    "data": {
                                        "type": "appStoreVersionLocalizations",
                                        "id": loc_id,
                                    }
                                }
                            },
                        }
                    },
                )
                if client.dry_run:
                    results.append(
                        sync.ItemResult(
                            key,
                            "would-upload",
                            f"Would create {display_type} set and upload {len(local_files)} PNGs",
                        )
                    )
                    continue
                set_id = created[1]["data"]["id"]
            else:
                set_id = existing_set["id"]
                # Idempotent replace: delete existing screenshots in the set.
                current = client.paginate(
                    f"/v1/appScreenshotSets/{set_id}/appScreenshots",
                    params={"limit": "50"},
                )
                for shot in current:
                    client.delete(
                        f"/v1/appScreenshots/{shot['id']}",
                        allow_statuses={404, 409},
                    )

            uploaded = 0
            for path in local_files[:10]:
                data = path.read_bytes()
                checksum = hashlib.md5(data).hexdigest()
                _status, reserved = client.post_json(
                    "/v1/appScreenshots",
                    {
                        "data": {
                            "type": "appScreenshots",
                            "attributes": {
                                "fileName": path.name,
                                "fileSize": len(data),
                            },
                            "relationships": {
                                "appScreenshotSet": {
                                    "data": {
                                        "type": "appScreenshotSets",
                                        "id": set_id,
                                    }
                                }
                            },
                        }
                    },
                )
                if client.dry_run:
                    uploaded += 1
                    continue
                _finish_screenshot_upload(client, reserved, data, checksum)
                uploaded += 1

            status_name = "would-upload" if client.dry_run else "uploaded"
            results.append(
                sync.ItemResult(
                    key,
                    status_name,
                    f"{display_type}: replaced set with {uploaded} PNG(s) from {folder}/",
                )
            )
        except sync.ASCError as exc:
            results.append(sync.ItemResult(key, "error", str(exc)))
        except Exception as exc:  # noqa: BLE001
            results.append(
                sync.ItemResult(key, "error", f"{type(exc).__name__}: {exc}")
            )

    return results


def run_presubmission(
    client: sync.ASCClient,
    app_id: str,
    *,
    screenshots_dir: Optional[Path] = DEFAULT_SCREENSHOTS_DIR,
    skip_screenshots: bool = False,
) -> list[sync.ItemResult]:
    """Run all pre-submission ASC steps; returns ItemResults for the summary."""
    results: list[sync.ItemResult] = []

    print("\n→ Verify App Store name + subtitle (read-only)")
    v = verify_name_subtitle(client, app_id)
    print(f"  {v.status}: {v.detail}")
    results.append(v)

    print("\n→ Privacy / support / marketing URLs")
    for item in sync_listing_urls(client, app_id):
        print(f"  {item.status}: {item.key} ({item.detail})")
        results.append(item)

    print("\n→ Age rating declaration")
    ar = sync_age_rating(client, app_id)
    print(f"  {ar.status}: {ar.detail}")
    results.append(ar)

    print("\n→ Availability (exclude EU 27, availableInNewTerritories=false)")
    av = sync_availability_exclude_eu(client, app_id)
    print(f"  {av.status}: {av.detail}")
    results.append(av)

    print("\n→ App price (Free)")
    price = sync_free_price(client, app_id)
    print(f"  {price.status}: {price.detail}")
    results.append(price)

    print("\n→ iCloud capability (KVS)")
    ic = sync_icloud_capability(client)
    print(f"  {ic.status}: {ic.detail}")
    results.append(ic)

    if skip_screenshots:
        print("\n→ Screenshots skipped")
        results.append(sync.ItemResult("screenshots", "skipped", "flag --skip-screenshots"))
    else:
        print("\n→ App Store screenshots (en-US)")
        dir_path = screenshots_dir or DEFAULT_SCREENSHOTS_DIR
        for item in sync_screenshots(client, app_id, dir_path):
            print(f"  {item.status}: {item.key} ({item.detail})")
            results.append(item)

    return results
