# Microsoft Store submission

The Windows workflow can produce an x64 MSIX package for the Microsoft Store. The existing Windows ZIP and Inno Setup installer remain available independently.

## Store logos

The MSIX package uses `images/Square44x44Logo.png` (44 x 44), `images/StoreLogo.png` (50 x 50), and `images/Square150x150Logo.png` (150 x 150). `images/StoreListingLogo.png` (300 x 300) is the recommended app tile icon for the Store listing; upload it in Partner Center separately.

## Configure the app identity

1. Create the app in [Partner Center](https://partner.microsoft.com/dashboard) and open **Product management > Product identity**.
2. Copy the exact **Package/Identity/Name**, **Publisher**, and **Package/Properties/PublisherDisplayName** values assigned by Partner Center. The manifest treats these identity values as case-sensitive.
3. In the GitHub repository, open **Settings > Secrets and variables > Actions > Variables** and add:
   - `MSIX_PACKAGE_NAME`: the Partner Center package name.
   - `MSIX_PUBLISHER`: the Partner Center publisher value.
   - `MSIX_PUBLISHER_DISPLAY_NAME`: the Partner Center publisher display name.

The Windows workflow skips MSIX packaging until all three variables are set. It fails if only some are configured. Do not use the example identities from documentation or create a certificate for a different publisher.

## Privacy policy

Partner Center requires a privacy policy URL. Use the published policy at
<https://christianhelle.com/sqlitequery/privacy.html>. Its source is
`docs/privacy.html`.

## Build and submit

1. Run the Windows workflow, or the release workflow after configuring the identity.
2. Download `SQLiteQueryAnalyzer_MSIX_v<version>` from the workflow run or the `.msix` release asset. The artifact also includes a `.cer` file for local testing.
3. In Partner Center, create or update the submission, upload the MSIX under **Packages**, complete the listing details and required policy information, then submit it for certification.
4. Review the [Microsoft Store readiness checklist](https://learn.microsoft.com/windows/apps/publish/store-readiness-checklist) and run the [Windows App Certification Kit](https://learn.microsoft.com/windows/uwp/debug-test-perf/windows-app-certification-kit) before submission.

The package targets x64 Windows Desktop and Windows 10 version 1809 (build 17763) or later. It declares the Microsoft Visual C++ desktop framework dependency so Windows can provide the runtime when the package is installed. Its four-part package version is derived monotonically from the repository-wide GitHub Actions run ID, avoiding version regressions between the independent Windows and release workflows. The fourth part remains `0` as required for Store packages.

Workflow runs can finish out of order, and rerunning a workflow keeps the same run ID and package version. Submit a package from the newest run only after confirming its version is higher than the version already published; start a new workflow run if you need a higher version.

The package is signed during CI with a temporary self-signed certificate matching the Partner Center publisher; Microsoft replaces the package signature after certification. No long-lived signing certificate or signing secret is required. To deploy a CI package on a test machine for local validation, trust the accompanying public certificate in the machine's **Trusted People** store first (this requires an elevated PowerShell prompt):

```powershell
Import-Certificate -FilePath '.\SQLiteQueryAnalyzer MSIX test certificate v<version>.cer' -CertStoreLocation Cert:\LocalMachine\TrustedPeople
```

Replace `<version>` with the release version. The workflow artifact uses the filename `SQLiteQueryAnalyzer.msix.cer`.

Remove the temporary certificate from that store after testing. Do not install this test certificate on customer machines; Store-delivered packages are signed by Microsoft.

For details, see Microsoft's [MSIX package requirements](https://learn.microsoft.com/windows/apps/publish/publish-your-app/msix/app-package-requirements) and [app identity instructions](https://learn.microsoft.com/windows/apps/publish/view-app-identity-details).
