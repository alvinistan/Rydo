# Brand files

The one place for the logo and the app icon. To change the brand, replace these files and run:

```bash
pip install pillow
python3 brand/apply.py
```

| File | Use |
|---|---|
| `app-icon.png` | Square, 1024 pixels: Android app icon and the icon in the browser tab |
| `logo-light.png` | On dark backgrounds: the header of the websites and apps |
| `logo.png` | On light backgrounds. Not used in the apps yet |

The name is a setting: `BRAND_NAME` for the backend, and the same variable when an Android app is built. `BRAND_LOGO_URL` can point the websites to another logo.
