#!/bin/bash

# Exit on any error
set -e

HELM_USERNAME="00000000-0000-0000-0000-000000000000"
login_json=$(az acr login -n "$ACR_NAME" -g "$RESOURCE_GROUP" --only-show-errors --expose-token --output json)
access_token=$(echo "$login_json" | jq -r '.accessToken')
echo "$access_token" | helm registry login "${ACR_NAME}.azurecr.io" --username "$HELM_USERNAME" --password-stdin

# Registry information
ACR_NAME="${ACR_NAME:-}" # Use environment variable or empty if not set
HELM_USERNAME="${HELM_USERNAME:-}" # Use environment variable or empty if not set

# Check if required environment variables are set
if [[ -z "$ACR_NAME" ]]; then
  echo "Error: ACR_NAME environment variable is not set"
  exit 1
fi

# Create directory for downloaded charts if it doesn't exist
OUTPUT_DIR="downloaded_charts"
mkdir -p "$OUTPUT_DIR"

# Get list of repositories in the registry using az cli
echo "Fetching repositories from ${ACR_NAME}.azurecr.io..."
REPOS=$(az acr repository list --name "$ACR_NAME" --output json | jq -r '.[] | select(startswith("helm/"))' | sort)

if [[ -z "$REPOS" ]]; then
  echo "No helm repositories found in ${ACR_NAME}.azurecr.io"
  exit 0
fi

echo "Found repositories: $REPOS"

# For each repository, list all available versions and download them
for REPO in $REPOS; do
  REPO_NAME=$(echo "$REPO" | sed 's|^helm/||')
  echo "Processing repository: $REPO_NAME"
  
  # Get all versions of the chart using az cli
  VERSIONS=$(az acr repository show-tags --name "$ACR_NAME" --repository "$REPO" --output json | jq -r '.[]' | sort)
  
  if [[ -z "$VERSIONS" ]]; then
    echo "No versions found for $REPO_NAME"
    continue
  fi
  
  echo "Found versions for $REPO_NAME: $VERSIONS"
  
  # Download each version
  for VERSION in $VERSIONS; do
    OUTPUT_FILE="${OUTPUT_DIR}/${REPO_NAME}-${VERSION}.tgz"
    
    echo "Downloading ${REPO_NAME} version ${VERSION} to ${OUTPUT_FILE}..."
    
    # Pull the chart
    helm pull "oci://${ACR_NAME}.azurecr.io/$REPO" --version "$VERSION" --destination "$OUTPUT_DIR"
    
    echo "Successfully downloaded ${OUTPUT_FILE}"
  done
done

echo "All charts have been downloaded to ${OUTPUT_DIR}"
