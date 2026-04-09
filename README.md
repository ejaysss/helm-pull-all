# helm-pull-all

Bash script for downloading all charts from a Helm repository.

## Features

- Downloads all charts from a specified Helm repository
- Supports downloading only the latest versions or all available versions
- Supports private repositories with basic authentication
- Can extract chart archives after download
- Can verify packages using provenance files
- Returns non-zero exit code when one or more downloads fail
- Designed for CLI use and publication as a small standalone GitHub utility

## Requirements

- Bash 4+
- [Helm](https://helm.sh/)
- [jq](https://jqlang.org/)

## Installation

Clone the repository and make the script executable:

```bash
git clone https://github.com/your-org/helm-pull-all.git
cd helm-pull-all
chmod +x helm-pull-all.sh
```

## Usage

```bash
./helm-pull-all.sh --repo-name NAME --repo-url URL [options]
```

## Required arguments

- `--repo-name NAME` — local Helm repository name
- `--repo-url URL` — Helm repository URL

## Optional arguments

- `--destination DIR` — output directory for downloaded charts  
  Default: `./downloaded-charts`
- `--all-versions` — download all available chart versions
- `--untar` — extract charts after download
- `--devel` — include development and pre-release versions
- `--verify` — verify packages against provenance files
- `--username USER` — repository username
- `--password PASS` — repository password
- `--fail-fast` — stop on first download error
- `--skip-repo-update` — do not run `helm repo update`
- `--help`, `-h` — show help
- `--version` — show script version

## Examples

### Download latest versions only

```bash
./helm-pull-all.sh \
  --repo-name rancher-stable \
  --repo-url https://releases.rancher.com/server-charts/stable \
  --destination ./charts
```

### Download all versions

```bash
./helm-pull-all.sh \
  --repo-name rancher-stable \
  --repo-url https://releases.rancher.com/server-charts/stable \
  --destination ./charts \
  --all-versions
```

### Download charts from a private repository

```bash
./helm-pull-all.sh \
  --repo-name private-repo \
  --repo-url https://example.com/charts \
  --username myuser \
  --password mypassword \
  --destination ./charts
```

### Download and extract charts

```bash
./helm-pull-all.sh \
  --repo-name rancher-stable \
  --repo-url https://releases.rancher.com/server-charts/stable \
  --destination ./charts \
  --untar
```

## How it works

The script performs the following steps:

1. Validates input arguments
2. Checks that `helm` and `jq` are installed
3. Adds the Helm repository if it does not already exist
4. Updates local Helm repository metadata unless `--skip-repo-update` is used
5. Retrieves the chart list with `helm search repo`
6. Iterates through chart names and versions
7. Downloads each chart with `helm pull`

## Exit codes

- `0` — success, all charts downloaded
- `1` — invalid input or runtime error
- `2` — completed with one or more failed downloads

## Security notes

- Passing credentials via command-line arguments may expose them in shell history and process lists
- For private repositories, prefer using isolated CI secrets or a dedicated runtime environment
- If `--verify` is used, ensure provenance files and key material are properly configured in the environment

## Limitations

- Helm does not provide a built-in command to pull an entire repository in one operation
- Download speed depends on repository size and network performance
- This script does not build a full local Helm mirror with a regenerated `index.yaml`
- Existing Helm repository configuration is reused when the same `--repo-name` already exists locally

## Suggested repository structure

```text
.
├── helm-pull-all.sh
├── README.md
├── LICENSE
└── .gitignore
```

## Minimal `.gitignore`

```gitignore
downloaded-charts/
charts/
*.tgz
```

## License

Choose the license that matches your publication requirements, for example MIT.

## Contributing

Issues and pull requests are welcome.
