#!/bin/bash

set -euo pipefail

echo "Backing up project website..."


# Source utils
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


echo "Loading environment variables..."
# Load environment variables.
if [ -f ${DIR}/../.env ]; then
    source ${DIR}/../.env
fi

echo "Setting project website in maintenance mode..."
# set project website in maintenance mode.
docker exec scs-project-website--drupal drush state:set system.maintenance_mode 1


TIMESTAMP=$(date +%Y%m%d%H%M%S)
TMP_DIR=/srv/backups/project-website/tmp/${TIMESTAMP}
echo "Creating temporary directory: ${TMP_DIR}"
mkdir -p ${TMP_DIR}

echo "Backing up project website database..."
# Backup the project website database.
docker exec "${SCS_CONTAINER_DATABASE}" mariadb-dump -u${PROJECT_WEBSITE_DB_USER} -p${PROJECT_WEBSITE_DB_PASSWORD} ${PROJECT_WEBSITE_DB_NAME} > ${TMP_DIR}/${PROJECT_WEBSITE_DB_NAME}.sql
# Tar the dump.

TAR_DIR=/srv/backups/project-website/${TIMESTAMP}
echo "Creating tar directory: ${TAR_DIR}"
mkdir -p ${TAR_DIR}

echo "Tarring project website..."
tar -czf ${TAR_DIR}/project-website.tar.gz -C ${TMP_DIR} ${PROJECT_WEBSITE_DB_NAME}.sql -C ${DIR}/volumes drupal-root

echo "Setting project website out of maintenance mode..."
# set project website out of maintenance mode.
docker exec scs-project-website--drupal drush state:set system.maintenance_mode 0

echo "Removing temporary directory..."
# Remove the tmp dir.
rm -rf ${TMP_DIR}


echo "Remove backups if more than 8 exist..."
# count if seven backups exist in /var/backups/scs-project-website.
BACKUP_COUNT=$(ls -1 /srv/backups/project-website | wc -l)
if [ ${BACKUP_COUNT} -gt 8 ]; then
    echo "Removing oldest backup..."
    # delete the oldest backup.
    rm -r /srv/backups/project-website/$(ls -1 /srv/backups/project-website | sort | head -n 1)
fi

# Return the path to the tar.gz file.
echo "${TAR_DIR}/project-website.tar.gz created"
