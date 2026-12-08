#!/usr/bin/env python3
"""Upload an .aab to a Google Play testing track.

The key comes from the PLAY_SERVICE_ACCOUNT_JSON environment variable and is never written to disk.
Usage: play_upload.py <file.aab> <release name>
"""
import json
import os
import sys

from google.oauth2 import service_account
from googleapiclient.discovery import build
from googleapiclient.http import MediaFileUpload

PACKAGE = "lk.diyaalert.diya_alert"
TRACK = "alpha"  # Closed testing - Alpha. Production is deliberately not automated.
# "draft" until the app's first review is approved, then set the repo variable PLAY_STATUS=completed.
STATUS = os.environ.get("PLAY_STATUS") or "draft"

aab, name = sys.argv[1], sys.argv[2]
creds = service_account.Credentials.from_service_account_info(
    json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"]),
    scopes=["https://www.googleapis.com/auth/androidpublisher"],
)
edits = build("androidpublisher", "v3", credentials=creds).edits()
edit = edits.insert(packageName=PACKAGE, body={}).execute()["id"]
bundle = edits.bundles().upload(
    packageName=PACKAGE,
    editId=edit,
    media_body=MediaFileUpload(aab, mimetype="application/octet-stream", resumable=True),
).execute(num_retries=3)
edits.tracks().update(
    packageName=PACKAGE,
    editId=edit,
    track=TRACK,
    body={"releases": [{"name": name, "versionCodes": [str(bundle["versionCode"])], "status": STATUS}]},
).execute()
edits.commit(packageName=PACKAGE, editId=edit).execute()
print(f"Uploaded version {bundle['versionCode']} to {TRACK} as {STATUS}")
