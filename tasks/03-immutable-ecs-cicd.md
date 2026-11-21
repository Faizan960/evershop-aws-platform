# Task 3 — immutable Evershop deployment

Validate the selected Evershop release's build/test commands before writing a Dockerfile. Build a container, scan it, tag with the Git commit SHA and push to ECR. Run ECS on EC2 in private application subnets behind an ALB.

Keep runtime configuration in SSM Parameter Store and secrets in Secrets Manager. Use CodePipeline + CodeBuild for lint/tests, image build, scan and ECR push. Use ECS blue/green deployment or CodeDeploy integration; verify target health, traffic shift and rollback. Run DB migrations as a controlled one-time deployment job, not in every instance boot hook.
