# Privacy rules for this repo (GDPR / RODO)

> **This repo is PUBLIC.** Anything committed here can be seen, copied and cached by anyone in the world, and removing it later does not undo that. So the rule is simple: **personal data never goes in.** Our real photos live in the private moodboard repo, and only *descriptions* of them come here.
>
> This is a practical team policy, not legal advice. If a real legal question comes up (a complaint, a request from someone in a photo), stop and ask a lawyer.

## What counts as personal data (never commit it)
Anything that identifies, or could identify, a living person, alone or together with other things:
- **Faces and people** in photos, even blurry or from behind when they can be recognised (clothes, place, time).
- **Number plates**, readable shop signs and house or flat numbers, street-name plates, and the name or number on a vehicle.
- **Names** (including on grave markers and name tags), e-mail addresses, phone numbers, home addresses, PESEL or ID numbers, bank accounts.
- **Location of a person:** GPS coordinates, and the hidden metadata of photos (EXIF: GPS, date, camera or phone, owner).
- **Secrets:** tokens, passwords, keys. Not personal data, but just as irreversible once public.
- **Special categories** (health, religion, politics, etc.): never, in any form.

## The principles we follow, in plain words
- **Data minimisation:** we publish the least possible. A mood, a colour or a layout is enough, so we describe it instead of publishing the photo of a real place with real people.
- **Purpose limitation:** a photo taken for private reference stays private. It is not "reused" in the game.
- **Consent or no person:** people in photos either agreed to the publication in advance, or they are removed (cropped out, or blurred so it cannot be undone). If in doubt, they are removed.
- **Storage limitation and erasure:** if someone asks to be removed, we remove them within days, from the files and from the history (see "If something leaked").
- **Integrity:** the automatic check below runs on every commit and every pull request.

## What is checked automatically
`tools/privacy-check.mjs` runs in three places: before every **commit** and **push** on your machine (`.githooks/`), and on every **pull request** (`.github/workflows/privacy.yml`, set it as a *required check*). It fails when it finds:
- a **photo with hidden metadata** (EXIF, XMP, IPTC, text chunks): strip it with `convert in.jpg -strip out.jpg`;
- a **file name that looks private**: names from the private moodboard (`zntk-NN-…`, `osiedle-NN-…`), `selfie`, `ekipa`, `ludzie`, `portrait`, scans such as `passport` or `invoice`, camera originals (`.heic`, `.dng`, …), key files (`.env`, `.pem`);
- **e-mail addresses, phone numbers, PESEL numbers, IBANs, GPS coordinates, access tokens, personal folder paths** inside text;
- **a link to a file in the private moodboard repo** (a link to the repo front page is fine);
- a **new image missing from the register** below.

It cannot see faces, number plates or readable signs in a photo. **That part is on us**, so the register below is a deliberate human step.

### Turn it on (once per clone)
```bash
sh tools/install-hooks.sh
```
Claude does this for you at the start of a session if the hooks are off. Never use `git commit --no-verify` to get around a failure: fix the cause. A false alarm goes into `.privacy-allow` (one line: `path | the reason`), or one line of text can carry `privacy-ok: reason`.

## Adding a photo (checklist)
1. **Is the photo needed?** A colour swatch or a sentence in `docs/MOODBOARD.md` is often enough.
2. **Source:** your own photo, or a free licence (Wikimedia Commons, Unsplash) with author and licence written next to it. Never a stock-site photo.
3. **People:** none recognisable. **Plates, signs, house numbers, name plates:** blurred or cropped (pixelate plus blur, so it cannot be reversed; never a black box drawn over a layer that can be removed).
4. **Metadata removed**, long side about 2000 px.
5. **Add a row to the register** below, in the same pull request.

## Photo register (new images)
Images that existed before this register (`docs/img/`) have no personal data in their file metadata (checked by the script); their source and licence are in `docs/MOODBOARD.md`. Every image **added from now on** gets a row:

| File | Source / licence | Faces, plates, signs removed | Checked by, date |
|---|---|---|---|
| | | | |

## If something leaked (do this in order, quickly)
1. **Don't panic, don't just delete the file**: a later commit leaves it in the history, and the forks and caches keep it.
2. **Secrets (tokens, keys): revoke them first**, before anything else. Deleting is not enough.
3. Tell the other two people and open an issue **without** repeating the data in it.
4. Remove it from the history (rewrite the history of the affected branch and `main`) and delete the branch. Pull request commits and cached views remain on GitHub until GitHub itself removes them, which only GitHub Support can do.
5. If a **person** is affected, tell them, and remove what they ask to remove. If a lawyer says the leak must be reported to the data-protection authority (in Poland UODO, within 72 hours of finding out, when there is a risk to people), do it.
6. Write down what happened and what changed so it doesn't repeat (the check usually gets a new rule).
