---
name: srht-send-email
description: >
  Send a git patch to a sourcehut mailing list through the local
  TutaBridge (Tuta mail) with git send-email, and confirm it reached the
  list archive. Use when asked to mail a patch to an sr.ht list
  (lists.sr.ht), "send it to sr.ht", or to check why a send through the
  bridge failed.
---

# Sending a patch to an sr.ht list through TutaBridge

sourcehut takes patches by mail: a patch sent to a project's list shows up
in the list archive as a patchset. On this laptop, mail leaves through
TutaBridge, which turns SMTP into Tuta API calls. Sending is public and
cannot be taken back, so a patch goes out once, after its owner has
approved the exact text.

## What is already set up

TutaBridge runs as an on-demand user service, from this repo's package.
systemd listens on 127.0.0.1:1025 (SMTP) and 127.0.0.1:1143 (IMAP). The
first connection starts the bridge on its own ports, 11025 and 11143 (set
in `~/.config/tutabridge/config.toml`), behind a `systemd-socket-proxyd`.
The bridge stops after 10 idle minutes. A cold start takes about 2 s.

git is already configured, and a send needs no flags for the server:

    sendemail.smtpserver      127.0.0.1
    sendemail.smtpserverport  1025
    sendemail.smtpencryption  ssl      # implicit TLS, self-signed cert
    sendemail.smtpuser        paulscoder@tutanota.com
    sendemail.from            Paul Scarrone <paul@scarrone.co>

The SMTP password is the bridge's own password (`tutabridge password`),
not the Tuta account password. git gets it from its credential helper.

## Sending

1. Make the patch from one commit, and read it before anything else:

       git format-patch -1 -o <dir>

   Check the author, the subject and that the trailers are in the last
   paragraph (`git log -1 --format='%(trailers)'`).

2. Check that the list has not already received it, so a retry does not
   post a duplicate:

       curl -s https://lists.sr.ht/~<owner>/<list> | grep -c '<subject words>'

3. Send it once:

       git send-email --confirm=never --to='~<owner>/<list>@lists.sr.ht' <dir>/0001-*.patch

   Success ends with `Result: 250` and a `Message-ID`. Do not retry a
   failure blindly: read the bridge log first (below).

4. Read it back off the archive. The patchset appears within a minute:

       curl -s https://lists.sr.ht/~<owner>/<list> | grep -o 'href="/~<owner>/<list>/patches/[0-9]*"' | head -1

   A send counts as delivered only when the archive shows it. A 250 from the
   bridge means Tuta accepted the mail, not that the list did.

## Sending a new revision

Send each new version as its own thread, never as a reply:

    git format-patch -1 -v2 -o <dir>
    git send-email --confirm=never --to='~<owner>/<list>@lists.sr.ht' <dir>/v2-0001-*.patch

sourcehut makes a patchset only from a mail that starts a thread. A `[PATCH
v2]` sent with `--in-reply-to` the v1 message is filed as a reply inside v1's
patchset: the archive keeps it, but it never shows as a version. A version
sent as its own thread becomes a new patchset that names itself a revision of
the earlier one, and sourcehut marks the earlier one superseded. Measured
2026-12-11: v2 sent as a reply stayed inside patchset 72904 as a message. The
same patch, sent as `[PATCH v3]` with no `--in-reply-to`, became patchset
72905, shown as a revision of 72904, and 72904 was marked superseded.

## Replying on the list

A reply has to be plain text, and it has to go out through the bridge.

- The Tuta web client always adds an HTML part, and sr.ht lists reject any
  mail with HTML. The list's mailer bounces it with "Please remove your
  text/html attachments and send again", and it never reaches the archive.
  Measured 2026-12-11.
- Mail sent through the bridge as `text/plain` only goes out as plain text.
  The bridge stores the body so that Tuta's HTML-to-text conversion gives
  back the original bytes, and it sets Tuta's `plaintext` send flag. So
  write replies in a plain-text client (aerc, neomutt, himalaya, or `git
  send-email` for a patch) that sends through 127.0.0.1:1025.
- Tuta replaces every Message-ID with its own, `<P8_...@scarrone.co>`, so
  the ID git prints is not the one the list holds. Take the real one from the
  archive's mbox: `curl -s
  https://lists.sr.ht/~<owner>/<list>/patches/<id>/mbox | grep -i
  '^Message-ID'`. A reply sent through the bridge to git's own ID still
  threaded: the bridge rewrote `In-Reply-To` to the Tuta ID, because it
  had sent the original.

## When a send fails

The bridge logs to the user journal:

    journalctl --user -u tutabridge.service --since '-5min' --no-pager -o cat

- `451 4.3.0 Sending through Tuta failed: ServerResponseError: Internal
  Server`, right after `Draft created`, is upstream issue #145
  (spartanz51/tutabridge). Tuta's server refuses a non-confidential draft
  whose default-valued fields were sent as empty strings. The fork build
  this repo pins (0.2.0-rc.3-encrypt-defaults) fixes it. If it comes back,
  check which build is installed:

      systemctl --user show tutabridge.service -p ExecStart --value

- Each failed send leaves its draft in the Tuta Drafts folder. Delete it
  there; it was never sent.
- `Login denied` means the wrong password: use `tutabridge password`.
- A plaintext SMTP probe reads nothing. The port speaks TLS from the first
  byte, so test with `openssl s_client -quiet -connect 127.0.0.1:1025`.
- Nothing listening on 1025: `systemctl --user start tutabridge-smtp.socket
  tutabridge-imap.socket`.

## Measured

2026-12-11: a burl patch went to ~ninjapanzer/burl-devel@lists.sr.ht this
way, Result 250, and appeared in the archive as patchset 72904.
