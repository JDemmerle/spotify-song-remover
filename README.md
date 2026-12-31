# Spotify song remover

A small web app optimised for phones: one tap removes the currently playing song from the playlist it is playing from and skips to the next song.

- **Lösche Song aus Playlist** – removes the current song from the playlist and plays the next one
- **Nächster Song** – just skips to the next song
- The status line shows the song that is playing now and the song that was removed last

Songs can only be removed from playlists you own (or collaborate on). Spotify-generated playlists, albums and artist radios cannot be edited.

## Requirements

- Docker with the Compose plugin (`docker compose`)
- Spotify Premium for every user (Spotify requires it for skipping songs via the Web API) and for the owner of the Spotify app
- A Spotify app from https://developer.spotify.com/dashboard. Register these redirect URIs in its settings:
  - `http://127.0.0.1:8888/callback` for local use (Spotify no longer accepts `localhost`)
  - `https://example.com/callback` for production (your own domain)

  New Spotify apps start in the *Personal* tier (formerly *Development Mode*): only accounts added under *User Management* can log in, at most five.

## Configuration

Copy the example file and fill in your values:

```bash
cp .env.example .env
chmod 600 .env
```

| Variable | Required | Default | Description |
|---|---|---|---|
| `SPOTIFY_CLIENT_ID` | yes | – | Client ID of your Spotify app |
| `SPOTIFY_CLIENT_SECRET` | yes | – | Client secret of your Spotify app |
| `SPOTIFY_REDIRECT_URL` | no | `http://127.0.0.1:8888/callback` | Must match a redirect URI of the Spotify app. An `https://` URL also enables HSTS. |
| `HOST_BIND` | no | `127.0.0.1` | Host IP the container port is published on. Use `0.0.0.0` only if the reverse proxy runs on another machine. |
| `HOST_PORT` | no | `8888` | Host port the container port is published on. |

`.env` contains the client secret and is excluded from git and from the Docker image.

## Running

```bash
docker compose up -d --build
```

Then open http://127.0.0.1:8888. The container restarts automatically (`restart: unless-stopped`), also after a reboot as long as the Docker service is enabled.

Useful commands:
```bash
docker compose logs -f    # show logs
docker compose ps         # status incl. health check
docker compose down       # stop and remove the container
```

The container runs as an unprivileged user with a read-only file system, all capabilities dropped and `no-new-privileges`.

### Without Compose

```bash
docker build -t spotify-song-remover .
docker run -d --name spotify-song-remover --restart unless-stopped --init \
  --env-file .env -p 127.0.0.1:8888:8888 \
  --read-only --cap-drop ALL --security-opt no-new-privileges:true \
  spotify-song-remover
```

## Production (reverse proxy)

The container only speaks plain HTTP on `127.0.0.1:8888`. Put a reverse proxy with TLS in front of it and set `SPOTIFY_REDIRECT_URL=https://example.com/callback` in `.env`. Example for Apache 2.4:
```apache
<VirtualHost *:80>
        ServerName      example.com

        Redirect permanent / https://example.com/
</VirtualHost>

<VirtualHost *:443>
        ServerName example.com

        ErrorLog ${APACHE_LOG_DIR}/example.com-error.log
        CustomLog ${APACHE_LOG_DIR}/example.com-access.log combined

        ProxyPreserveHost On
        ProxyPass / http://127.0.0.1:8888/
        ProxyPassReverse / http://127.0.0.1:8888/

        SSLEngine On
        SSLCertificateFile /etc/acme.sh/certs/example.com/example.com.cer
        SSLCertificateKeyFile /etc/acme.sh/certs/example.com/example.com.key
        SSLCertificateChainFile /etc/acme.sh/certs/example.com/ca.cer
</VirtualHost>
```

If the reverse proxy itself runs as a container, you can instead put both into a shared Docker network, remove the `ports:` section from `compose.yaml` and let the proxy connect to `http://spotify-song-remover:8888`.

### Updating

```bash
git pull
docker compose up -d --build
```

Every change (including files in `public/`) requires rebuilding the image.

## How it works

The Node.js backend (`app.js`, running in the container) only handles the Spotify login (OAuth2 Authorization Code flow), so the client secret never leaves the server. The page in `public/` then calls the Spotify Web API directly from the browser. The access token is only kept in memory and the refresh token in the browser's `sessionStorage`, so you have to log in again after closing the tab.
