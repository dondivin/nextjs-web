# Storage: where uploaded files live

Back office → **Settings → Storage** (owners only). Code: `src/storage/` (`locations.ts`, `drivers.ts`, `plugin.ts`, `move.ts`).

## Places
| Place | What it is |
|---|---|
| **This server** | The VPS disk, folder `STORAGE_DIR` (default `./uploads`). Free and fast; **must be backed up** (files are lost with the server). |
| **Cloudflare R2 (server settings)** | The bucket from `R2_*` in `.env`, as before. Shown only when those variables are set. Earlier uploads are there. |
| **Storage services** | Added on the page: Cloudflare R2, Backblaze B2, Wasabi, Amazon S3, DigitalOcean Spaces, any S3-compatible service. |

Files: site images (`media`: logos, partners, stickers, wallpapers, avatars), chat pictures, voice messages, personal stickers.

## How it works
- **Use for new uploads** chooses where new files go. It is tested first. No restart.
- Every file records its place (`storageLocation`). Changing the setting never breaks older files.
- **Move files** copies every file to the chosen place, checks each copy's size, switches it, and (option) deletes the old copy.
  It runs on the server; leaving the page is fine; it can be stopped and started again (moved files are skipped).
- Files from before this feature get their place recorded at start-up (R2 when `R2_*` is set, otherwise the project folder).
- Keys of added services are stored encrypted with `CHAT_MASTER_KEY` (without it, services can't be added) and never shown again.
  `pnpm chat:crypto --rotate` re-locks them too.
- **Public address** (optional, per service): site images load straight from it (CDN). Chat files always go through the
  site, which checks who may see them.
- A service that stops answering: pages get an error after about 20 s instead of hanging; uploads are refused (nothing half-saved).
- A place removed while files still point to it shows "Not configured": put the settings back to make them visible again.

## Adding Cloudflare R2
R2 → create a bucket → **Manage API tokens** → token with *Object Read & Write* on that bucket. Endpoint
`https://<account id>.r2.cloudflarestorage.com`, region `auto`. Public address: the bucket's custom domain (optional).

## Disk
The page shows the disk that holds `STORAGE_DIR` (warning under 15% free). With files on this server, back up `STORAGE_DIR`
together with the database (docs/DEPLOYMENT.md).
