# CI/CD implementation notes

Use a GitHub-connected CodePipeline source. CodeBuild should install pinned dependencies, run lint/unit tests, build and scan the container, push an immutable commit-SHA tag to ECR, publish an image reference artifact and trigger ECS blue/green deployment. Verify target health and rollback. Store ordinary config in SSM Parameter Store and secrets in Secrets Manager. Do not create a Dockerfile/buildspec until upstream Evershop build commands are validated.
