#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_NAME="$(basename "$0")"
SCRIPT_VERSION="1.0.0"

DEFAULT_DESTINATION="./downloaded-charts"

REPO_NAME=""
REPO_URL=""
DESTINATION="$DEFAULT_DESTINATION"
ALL_VERSIONS="false"
UNTAR="false"
DEVEL="false"
VERIFY="false"
USERNAME=""
PASSWORD=""
FAIL_FAST="false"
SKIP_REPO_UPDATE="false"

print_usage() {
  cat <<EOF
$SCRIPT_NAME v$SCRIPT_VERSION

Download all Helm charts from a repository.

Usage:
  $SCRIPT_NAME --repo-name NAME --repo-url URL [options]

Required arguments:
  --repo-name NAME         Local Helm repository name
  --repo-url URL           Helm repository URL

Optional arguments:
  --destination DIR        Output directory for downloaded charts
                           Default: $DEFAULT_DESTINATION
  --all-versions           Download all available chart versions
  --untar                  Extract charts after download
  --devel                  Include development and pre-release versions
  --verify                 Verify packages against provenance files
  --username USER          Repository username
  --password PASS          Repository password
  --fail-fast              Stop on first download error
  --skip-repo-update       Do not run 'helm repo update'
  --help, -h               Show this help
  --version                Show script version

Examples:
  $SCRIPT_NAME \
    --repo-name rancher-stable \
    --repo-url https://releases.rancher.com/server-charts/stable \
    --destination ./charts

  $SCRIPT_NAME \
    --repo-name rancher-stable \
    --repo-url https://releases.rancher.com/server-charts/stable \
    --destination ./charts \
    --all-versions

Requirements:
  - helm
  - jq
EOF
}

print_version() {
  printf '%s\n' "$SCRIPT_VERSION"
}

log() {
  printf '[INFO] %s\n' "$*"
}

warn() {
  printf '[WARN] %s\n' "$*" >&2
}

error() {
  printf '[ERROR] %s\n' "$*" >&2
}

die() {
  error "$*"
  exit 1
}

require_command() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || die "Required command not found: $cmd"
}

cleanup_on_error() {
  local exit_code=$?
  if [[ $exit_code -ne 0 ]]; then
    error "Script failed with exit code $exit_code"
  fi
  exit "$exit_code"
}

trap cleanup_on_error ERR

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --repo-name)
        [[ $# -ge 2 ]] || die "Missing value for --repo-name"
        REPO_NAME="$2"
        shift 2
        ;;
      --repo-url)
        [[ $# -ge 2 ]] || die "Missing value for --repo-url"
        REPO_URL="$2"
        shift 2
        ;;
      --destination)
        [[ $# -ge 2 ]] || die "Missing value for --destination"
        DESTINATION="$2"
        shift 2
        ;;
      --all-versions)
        ALL_VERSIONS="true"
        shift
        ;;
      --untar)
        UNTAR="true"
        shift
        ;;
      --devel)
        DEVEL="true"
        shift
        ;;
      --verify)
        VERIFY="true"
        shift
        ;;
      --username)
        [[ $# -ge 2 ]] || die "Missing value for --username"
        USERNAME="$2"
        shift 2
        ;;
      --password)
        [[ $# -ge 2 ]] || die "Missing value for --password"
        PASSWORD="$2"
        shift 2
        ;;
      --fail-fast)
        FAIL_FAST="true"
        shift
        ;;
      --skip-repo-update)
        SKIP_REPO_UPDATE="true"
        shift
        ;;
      --help|-h)
        print_usage
        exit 0
        ;;
      --version)
        print_version
        exit 0
        ;;
      *)
        die "Unknown argument: $1"
        ;;
    esac
  done
}

validate_args() {
  [[ -n "$REPO_NAME" ]] || die "--repo-name is required"
  [[ -n "$REPO_URL" ]] || die "--repo-url is required"

  if [[ -n "$PASSWORD" && -z "$USERNAME" ]]; then
    die "--password requires --username"
  fi
}

prepare_environment() {
  require_command helm
  require_command jq

  mkdir -p "$DESTINATION"
}

helm_repo_exists() {
  helm repo list -o json | jq -e --arg name "$REPO_NAME" '.[] | select(.name == $name)' >/dev/null
}

ensure_repo() {
  if helm_repo_exists; then
    log "Helm repository '$REPO_NAME' already exists"
  else
    log "Adding Helm repository '$REPO_NAME'"
    local add_args=()
    add_args+=(repo add "$REPO_NAME" "$REPO_URL")

    if [[ -n "$USERNAME" ]]; then
      add_args+=(--username "$USERNAME")
    fi

    if [[ -n "$PASSWORD" ]]; then
      add_args+=(--password "$PASSWORD")
    fi

    helm "${add_args[@]}"
  fi

  if [[ "$SKIP_REPO_UPDATE" == "false" ]]; then
    log "Updating Helm repositories"
    helm repo update
  else
    log "Skipping 'helm repo update'"
  fi
}

get_chart_list() {
  local search_args=()
  search_args+=(search repo "$REPO_NAME" -o json)

  if [[ "$ALL_VERSIONS" == "true" ]]; then
    search_args+=(--versions)
  fi

  if [[ "$DEVEL" == "true" ]]; then
    search_args+=(--devel)
  fi

  helm "${search_args[@]}"
}

download_chart() {
  local chart_name="$1"
  local chart_version="$2"

  local pull_args=()
  pull_args+=(pull "$chart_name" --version "$chart_version" --destination "$DESTINATION")

  if [[ "$UNTAR" == "true" ]]; then
    pull_args+=(--untar)
  fi

  if [[ "$VERIFY" == "true" ]]; then
    pull_args+=(--verify)
  fi

  helm "${pull_args[@]}"
}

main() {
  parse_args "$@"
  validate_args
  prepare_environment
  ensure_repo

  log "Fetching chart list from repository '$REPO_NAME'"
  local charts_json
  charts_json="$(get_chart_list)"

  local total_count
  total_count="$(jq 'length' <<<"$charts_json")"

  if [[ "$total_count" -eq 0 ]]; then
    die "No charts found in repository '$REPO_NAME'"
  fi

  log "Found $total_count chart entries"
  log "Destination directory: $DESTINATION"

  local success_count=0
  local fail_count=0

  while IFS=$'\t' read -r chart_name chart_version; do
    [[ -n "$chart_name" ]] || continue
    [[ -n "$chart_version" ]] || continue

    log "Downloading $chart_name@$chart_version"

    if download_chart "$chart_name" "$chart_version"; then
      success_count=$((success_count + 1))
    else
      fail_count=$((fail_count + 1))
      error "Failed to download $chart_name@$chart_version"

      if [[ "$FAIL_FAST" == "true" ]]; then
        die "Stopping due to --fail-fast"
      fi
    fi
  done < <(jq -r '.[] | [.name, .version] | @tsv' <<<"$charts_json")

  log "Download completed"
  log "Successful downloads: $success_count"
  log "Failed downloads: $fail_count"

  if [[ "$fail_count" -gt 0 ]]; then
    exit 2
  fi
}

main "$@"
