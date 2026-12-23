# GitHub project imports

Buildify uses a GitHub App for repository selection and device authorization for the signed-in user. Imports run on the native device. A hosted Buildify account is optional.

Standard native builds use the public identifiers for [Hostanyy](https://github.com/apps/hostanyy). Launching from an IDE or using `flutter run` needs no GitHub configuration. Repository selection happens on GitHub after tapping **Choose repositories on GitHub**.

## Optional custom GitHub App

1. [Register a GitHub App](https://github.com/settings/apps/new). Use the product homepage, enable Device Flow and disable webhooks. Leave the callback and setup URLs empty. Allow installation on other accounts if distributing the app.
2. Grant **Contents — Read-only** and the required read-only Metadata permission. Leave all other permissions disabled. Keep expiring user tokens enabled.
3. Copy the public **Client ID** and the **slug** from the end of the app's public URL at `https://github.com/apps/<slug>`. An OAuth App client ID from an older build cannot provide installation permissions. Never include a client secret, private key or personal access token in the build.
4. Run a native build with both public values.

```powershell
flutter run --dart-define=GITHUB_CLIENT_ID=YOUR_CLIENT_ID --dart-define=GITHUB_APP_SLUG=YOUR_SLUG
```

For local Android releases, set those two keys in the ignored root `.env` and run `scripts/build-android-local.ps1`. Flutter does not read this file automatically. For tagged releases set GitHub Actions repository variables `BUILDIFY_GITHUB_CLIENT_ID` and `BUILDIFY_GITHUB_APP_SLUG`. Leave both blank to use Hostanyy. Providing only one disables GitHub imports to avoid mixing app identities.

## Import and verify

1. Open **Host a Project → GitHub**. Buildify checks for an existing session. On the first connection, choose **Continue with GitHub → Copy code and open GitHub**. Paste the code and approve on GitHub. A valid existing session opens the repository picker directly.
2. From **Choose a repository**, choose **Choose repositories on GitHub** or **Give it access on GitHub**. Select the account, choose **Only select repositories**, select a private test repository and save. Organization owners may need to approve requests.
3. On Android, Buildify requests closure of its own Custom Tab after successful device authorization or a confirmed change to the repository IDs returned by GitHub. It checks every 3 to 10 seconds for up to three minutes while editing access. No callback server is required. A canceled edit, unchanged selection, or pending approval does not count as a new grant. If the browser stays open, close the tab and refresh. Desktop browsers must be closed manually.
4. Check the new repository appears under its owner and unselected repositories are absent. Choose **Import**, verify the branch in **Set up**, and use **Change** to edit the settings. **Save and import** clones the branch before returning to Projects. Start the server separately. If access is revoked, retrying the import must fail without registering a project.
5. Use the account menu or sidebar to refresh or manage access. You can also edit access in [GitHub installation settings](https://github.com/settings/installations). If authorization expires, reconnect with a new code.

Android uses a browser-managed Custom Tab, preferring Chrome when available. iOS uses an in-app browser. Only the short user code is copied to the clipboard. Enter credentials directly on GitHub.

Buildify stores the user token in secure storage and checks installation access again before cloning. Revoke any old OAuth App authorization in [GitHub settings](https://github.com/settings/applications). Removing local credentials does not revoke the grant on GitHub. Revocation does not erase previously imported files.

The native clone downloads history, then removes `.git` before registering the project. Allow space for the full clone. Symbolic links are unsupported. Submodules and Git LFS objects are not fetched separately. Imports are one-time checkouts with no background sync. Review the publish directory before exposing private source files.

See GitHub's [device authorization guide](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-user-access-token-for-a-github-app) and [installation endpoints](https://docs.github.com/en/rest/apps/installations).
