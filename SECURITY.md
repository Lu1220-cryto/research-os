# Security and privacy boundary

Research OS is designed to keep credentials and scientific data outside the control-plane repository.

## Never commit

- passwords, API keys, OAuth codes, access tokens, cookies or session IDs;
- `.env` files containing real values;
- NAS/QuickConnect addresses tied to a private server;
- unpublished datasets, raw matrices, FASTQ/BAM/H5AD files or database dumps;
- private Current State, Decision, finding, handoff or mentor-feedback documents;
- logs or receipts that may contain local paths, prompts or account identifiers.

Use placeholders in registries and project adapters. Store secrets in the operating system or the tool's official credential manager, not in Markdown, YAML or JSON.

## Network behavior

The bundled control-plane and learning tools are local by default. The optional NAS verifier performs a network request only when the caller explicitly provides the required endpoint and session material. The optional collaboration bridge invokes a separately installed CLI and writes a structured local receipt.

## Reporting a vulnerability

Open a GitHub issue containing a minimal reproduction without credentials, private paths or scientific data. For a report that cannot safely be public, use GitHub's private vulnerability reporting feature if enabled.
