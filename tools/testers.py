#!/usr/bin/env python3
"""Gives an uploaded build to groups of testers in TestFlight.

    tools/testers.py                                  shows the builds and the groups
    tools/testers.py <build> "<what to test>" <group>...   gives it to them

Waits until Apple has processed the build, fills in what to test, adds the
build to the groups, and offers it for the beta review.

Needs a key for App Store Connect (Users and Access, Integrations, role App
Manager). Apple's file AuthKey_<id>.p8 goes in ~/.appstoreconnect/private_keys
and never in this repository; `local.env` names it, beside BUNDLE:
    ASC_KEY=<key id>
    ASC_ISSUER=<issuer id>
"""

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

API = "https://api.appstoreconnect.apple.com/v1/"
HERE = os.path.dirname(os.path.abspath(__file__))


def settings():
    found = {}
    with open(os.path.join(HERE, "..", "local.env")) as lines:
        for line in lines:
            name, is_set, value = line.strip().partition("=")
            if is_set:
                found[name] = value.strip("\"'")
    missing = [name for name in ("BUNDLE", "ASC_KEY", "ASC_ISSUER") if not found.get(name)]
    if missing:
        sys.exit(f"local.env lacks {', '.join(missing)} (see the top of this script)")
    return found


def plain(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


def token(key_id, issuer, pem):
    """A pass for ten minutes, signed with the key."""
    now = int(time.time())
    head = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    body = {"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    text = b".".join(plain(json.dumps(part).encode()) for part in (head, body))
    key = serialization.load_pem_private_key(pem, None)
    r, s = decode_dss_signature(key.sign(text, ec.ECDSA(hashes.SHA256())))
    return (text + b"." + plain(r.to_bytes(32, "big") + s.to_bytes(32, "big"))).decode()


class Store:
    def __init__(self, found):
        self.key, self.issuer = found["ASC_KEY"], found["ASC_ISSUER"]
        with open(os.path.expanduser(f"~/.appstoreconnect/private_keys/AuthKey_{self.key}.p8"), "rb") as file:
            self.pem = file.read()

    def ask(self, path, body=None, method=None, **query):
        url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
        request = urllib.request.Request(url, json.dumps({"data": body}).encode() if body else None,
                                         {"Authorization": "Bearer " + token(self.key, self.issuer, self.pem),
                                          "Content-Type": "application/json"}, method=method)
        with urllib.request.urlopen(request, timeout=30) as answer:
            text = answer.read()
        return json.loads(text)["data"] if text else None


def why(error):
    try:
        return "; ".join(each.get("detail", each["title"]) for each in json.load(error)["errors"])
    except (ValueError, KeyError):
        return str(error)


def build_when_ready(store, app, number):
    for _ in range(60):
        builds = store.ask("builds", **{"filter[app]": app, "filter[version]": number})
        state = builds[0]["attributes"]["processingState"] if builds else "not there yet"
        if state == "VALID":
            return builds[0]["id"]
        if state in ("FAILED", "INVALID"):
            sys.exit(f"Apple says build {number} is {state}")
        print(f"build {number}: {state}, waiting", flush=True)
        time.sleep(30)
    sys.exit(f"build {number} is still not ready after half an hour")


def say_what_to_test(store, build, text):
    there = store.ask(f"builds/{build}/betaBuildLocalizations")
    for each in there:
        store.ask("betaBuildLocalizations/" + each["id"], {"type": "betaBuildLocalizations", "id": each["id"],
                  "attributes": {"whatsNew": text}}, "PATCH")
    if not there:
        store.ask("betaBuildLocalizations", {"type": "betaBuildLocalizations",
                  "attributes": {"locale": "en-US", "whatsNew": text},
                  "relationships": {"build": {"data": {"type": "builds", "id": build}}}})


def main():
    found = settings()
    store = Store(found)
    app = store.ask("apps", **{"filter[bundleId]": found["BUNDLE"]})[0]["id"]
    groups = {each["attributes"]["name"]: each["id"] for each in store.ask("betaGroups", **{"filter[app]": app})}
    if len(sys.argv) < 4:
        print("groups:", ", ".join(groups))
        for each in store.ask("builds", **{"filter[app]": app, "sort": "-uploadedDate", "limit": 5}):
            detail = store.ask(f"builds/{each['id']}/buildBetaDetail")["attributes"]
            print(f"build {each['attributes']['version']}: {detail['externalBuildState']}")
        return

    number, text, wanted = sys.argv[1], sys.argv[2], sys.argv[3:]
    unknown = [name for name in wanted if name not in groups]
    if unknown:
        sys.exit(f"no such group: {', '.join(unknown)} (there is: {', '.join(groups)})")
    build = build_when_ready(store, app, number)
    say_what_to_test(store, build, text)
    store.ask(f"builds/{build}/relationships/betaGroups",
              [{"type": "betaGroups", "id": groups[name]} for name in wanted], "POST")
    print(f"build {number} given to {', '.join(wanted)}")
    try:
        store.ask("betaAppReviewSubmissions", {"type": "betaAppReviewSubmissions",
                  "relationships": {"build": {"data": {"type": "builds", "id": build}}}})
        print("offered for the beta review")
    except urllib.error.HTTPError as error:
        print("not offered for the beta review:", why(error))


if __name__ == "__main__":
    try:
        main()
    except urllib.error.HTTPError as error:
        sys.exit(f"App Store Connect says {error.code}: {why(error)}")
