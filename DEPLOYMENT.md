# DEPLOYMENT

## core

Automated deployment via GitHub Actions to a custom [Dokploy](https://dokploy.com/) instance.

## website

Run `mise run website:deploy` to build `website/` and upload static assets to the Aliyun ECS instance.

OpenResty maps unknown extensions (including `.sh`) to `application/octet-stream`, which makes browsers download scripts. Keep this location in the site server block so they render as raw text (curl ignores Content-Type either way):

```nginx
location ~* \.(sh|bash|zsh)$ {
    types { text/plain sh bash zsh; }
    default_type text/plain;
    charset utf-8;
}
```
