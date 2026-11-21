# Evershop integration

Select and pin an Evershop release. Confirm its supported Node version, package manager, build command, runtime port, health endpoint, persistent storage requirements and database migration process before creating the Dockerfile. Keep application secrets out of the image. Inject configuration at runtime through SSM/Secrets Manager. Ensure uploaded product images use the S3 integration rather than container-local storage.
