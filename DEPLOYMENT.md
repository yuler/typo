# DEPLOYMENT

## core

Automated deployment via GitHub Actions to a custom [Dokploy](https://dokploy.com/) instance.

## web

Run `mise run web:deploy` to build `web/` and upload static assets to the Aliyun ECS instance.

OpenResty maps unknown extensions (including `.sh`) to `application/octet-stream`, which makes browsers download `/install.sh`. Keep this location in the site server block so View opens as raw text (curl ignores Content-Type either way):

```nginx
location = /install.sh {
    types { text/plain sh; }
    default_type text/plain;
    charset utf-8;
}
```
