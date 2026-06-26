# Guardian E2E Review and Coder Handoff

This package contains one script:

`guardian_e2e_review_and_coder_handoff_v1.sh`

Run it on the SIEM/SOAR VM:

```bash
tar -xzf guardian_e2e_review_handoff_v1.tar.gz
cd guardian_e2e_review_handoff_v1
sudo chmod +x guardian_e2e_review_and_coder_handoff_v1.sh
sudo APP_USER='admin' APP_PASS='admin123' ./guardian_e2e_review_and_coder_handoff_v1.sh
```

It creates:

```text
/opt/siem-soar/runtime/reports/guardian_e2e_review_handoff/<timestamp>/
```

Main outputs:

- Complete architecture and coder handoff Markdown
- Coder starter guide
- Feature and workflow catalog
- Route/API verification matrix CSV
- Findings CSV
- Evidence files
- Compressed archive under `/opt/siem-soar/runtime/deployment_packages/`

Note: this performs HTTP/API/file/service validation. Pixel-perfect browser QA still requires a browser automation tool such as Playwright.
