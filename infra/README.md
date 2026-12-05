# Infrastructure notes

The root configurations are in `envs/sandbox` and `envs/production`. Each uses the existing S3 backend and DynamoDB lock table from the original project. The `main.tf` file deliberately uses only the core resources required for a first working deployment.

Do not change the backend bucket/table unless you have bootstrapped replacement resources and intentionally migrated the state.
