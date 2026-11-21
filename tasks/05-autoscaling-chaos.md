# Task 5 — mixed capacity and resilience

Use an EC2 Auto Scaling group with a mixed instances policy: baseline On-Demand capacity plus Spot diversification. Attach to the ALB target group. Configure health checks and scaling policies using CPU and ALB requests per target.

Use lifecycle hooks for graceful drain/warm-up with bounded heartbeats and timeout handling. Do not run schema migrations in lifecycle hooks. Exercise termination of one instance and a controlled AZ impairment in a disposable lab; capture replacement, target health, error rate and recovery evidence. Do not run destructive chaos tests against production.
