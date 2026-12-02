# Microsoft Store submission

The Windows workflow can produce an x64 MSIX package for the Microsoft Store. The existing Windows ZIP and Inno Setup installer remain available independently.

## Configure the app identity

1. Create the app in [Partner Center](https://partner.microsoft.com/dashboard) and open **Product management > App identity**.
2. Copy the exact **Package/Identity/Name** and **Publisher** values assigned by Partner Center. The manifest treats both values as case-sensitive.
3. In the GitHub repository, open **Settings > Secrets and variables > Actions > Variables** and add:
   - `MSIX_PACKAGE_NAME`: the Partner Center package name.
   - `MSIX_PUBLISHER`: the Partner Center publisher value.

The Windows workflow skips MSIX packaging until both variables are set. It fails if only one is configured. Do not use the example identities from documentation or create a certificate for a different publisher.

## Build and submit

1. Run the Windows workflow, or the release workflow after configuring the identity.
2. Download `SQLiteQueryAnalyzer_MSIX_v<version>` from the workflow run or the `.msix` release asset.
3. In Partner Center, create or update the submission, upload the MSIX under **Packages**, complete the listing details and required policy information, then submit it for certification.
4. Review the [Microsoft Store readiness checklist](https://learn.microsoft.com/windows/apps/publish/store-readiness-checklist) and run the [Windows App Certification Kit](https://learn.microsoft.com/windows/uwp/debug-test-perf/windows-app-certification-kit) before submission.

The package targets x64 Windows Desktop and Windows 10 version 1809 (build 17763) or later. Its four-part package version is derived from the workflow version, uses a nonzero first part, and keeps the fourth part at `0` as required for Store packages. The package is signed during CI with a temporary self-signed certificate matching the Partner Center publisher; Microsoft replaces the package signature after certification. No long-lived signing certificate or signing secret is required.

For details, see Microsoft's [MSIX package requirements](https://learn.microsoft.com/windows/apps/publish/publish-your-app/msix/app-package-requirements) and [app identity instructions](https://learn.microsoft.com/windows/apps/publish/view-app-identity-details).
