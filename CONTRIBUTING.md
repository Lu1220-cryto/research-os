# Contributing

Contributions are welcome when they preserve the system's authority and evidence boundaries.

## Development rules

- Keep examples synthetic and portable.
- Do not add real credentials, personal absolute paths, private server names or unpublished scientific material.
- Default mutations to dry-run; require an explicit apply flag for writes.
- Keep scientific claims proportional to their evidence.
- Preserve user-only decisions for approval, mastery, review scheduling and destructive actions.
- Add or update a deterministic regression test for behavior changes.
- Support Windows PowerShell 5.1 unless a change explicitly documents a newer requirement.

Run the public test suite before opening a pull request:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\run_public_tests.ps1
```
