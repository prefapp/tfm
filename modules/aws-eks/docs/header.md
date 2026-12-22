# AWS EKS Terraform Module

## Overview

This Terraform module provides a comprehensive and production-ready solution for deploying and managing **Amazon Elastic Kubernetes Service (EKS)** clusters on AWS. It abstracts the complexity of EKS infrastructure provisioning while maintaining flexibility and following AWS best practices for security, networking, and operational excellence.

The module is designed to handle both simple and complex EKS deployments, from basic development clusters to enterprise-grade production environments with advanced networking, security, and observability requirements. It seamlessly integrates with existing VPC infrastructure through flexible resource discovery mechanisms and provides extensive customization options for nodes, addons, IAM roles, and security policies.

Below is a description of the main features and components of the module:

- **EKS Configuration**: Allows the creation of an EKS cluster with custom options such as the _Kubernetes_ version, API access, and efficient node management.
- **Node Group Management**: Facilitates the creation and management of node groups with various configurations, such as instance types, desired, minimum, and maximum capacity, and tags.
- **IAM Authentication and Authorization**: Offers flexibility in managing IAM users and roles for authentication in the EKS cluster, allowing the addition of additional IAM users and roles.
- **Backstage and ArgoCD Integrations**: Optionally discovers customer IAM roles and grants read-only or cluster-admin Kubernetes access through EKS access entries. The default role names and tags are intended for integration with [Firestartr](https://docs.firestartr.dev/docs/), and can be overridden for other role conventions.
- **Addon Configuration**: Includes options to enable essential addons such as _CoreDNS_, _kube-proxy_, and _VPC CNI_, as well as the ability to add custom addons.
- **Addon Ordering**: `vpc-cni` and `eks-pod-identity-agent` are always created before node groups (`before_compute = true`), because nodes need them to join the cluster. Their `before_compute` value cannot be set to `false`, but any other setting (e.g. `addon_version`, `configuration_values`) can still be overridden in `cluster_addons`. For all other addons, `before_compute` can be set freely.
- **Additional Security**: Allows the addition of extra security rules to control traffic, as well as the creation of specific IAM roles for services like _ALB Ingress Controller_, _CloudWatch_, _EFS CSI Driver_, and _ExternalDNS_.

## Key Features

- **EKS Cluster Provisioning**: Automatically provisions an Amazon EKS cluster for scalable and managed Kubernetes workloads.
- **Karpenter Integration (Optional)**: Generates required data and IAM roles for seamless integration with Karpenter, an open-source Kubernetes autoscaler.
- **IAM Roles Creation for Addons**:
  - **EBS (Elastic Block Store)**: Enables dynamic provisioning and management of EBS volumes via the EBS CSI driver.
  - **EFS (Elastic File System)**: Supports EFS CSI driver for persistent, scalable file storage in Kubernetes pods.
  - **External DNS**: Allows ExternalDNS to manage DNS records in Route53 automatically from Kubernetes resources.
  - **Parameter Store**: Grants access to AWS Systems Manager Parameter Store for secure configuration and secrets management in workloads.

Backstage and ArgoCD access entries are opt-in and disabled by default. Enabling the Backstage entry associates cluster-scoped `AmazonEKSAdminViewPolicy` with its EKS access entry. This read-only policy allows reading all Kubernetes resources, including Secrets; Backstage's configuration determines whether it reads Secrets. Enabling the ArgoCD entry associates cluster-scoped `AmazonEKSClusterAdminPolicy`, including RBAC administration. For each integration, configure the exact IAM role name and a non-empty map of required role tags; all configured tags must match before access is granted. The defaults (`FirestartrBackstageReader` / `FirestartrArgoCDAdmin` and their `FirestartrIntegration`, `ManagedBy`, and `ProvisionedBy` tags) are intended for integration with [Firestartr](https://docs.firestartr.dev/docs/). The module requires exactly one role with the configured name and tags for each enabled option; the reserved generated access-entry keys cannot also be declared in `access_entries`. Existing resources can be imported at `module.<call-name>.module.eks.aws_eks_access_entry.this["firestartr_backstage_reader"]` or `module.<call-name>.module.eks.aws_eks_access_entry.this["firestartr_argocd_admin"]` using `<cluster-name>:<role-arn>`, and at `module.<call-name>.module.eks.aws_eks_access_policy_association.this["firestartr_backstage_reader_AmazonEKSAdminViewPolicy"]` or `module.<call-name>.module.eks.aws_eks_access_policy_association.this["firestartr_argocd_admin_AmazonEKSClusterAdminPolicy"]` using `<cluster-name>#<role-arn>#<policy-arn>`. Replace `<call-name>` with the name assigned to this module in the caller's Terraform configuration. Disabling an option destroys its EKS access-policy association and access entry but does not delete the discovered IAM role.

```hcl
enable_backstage_reader_access_entry = true
enable_argocd_admin_access_entry     = false

# Defaults target the Firestartr IAM roles and tags. Override both values to
# discover a role provisioned with a different naming/tagging convention.
backstage_reader_role_name = "PlatformBackstageReader"
backstage_reader_role_tags = {
  Integration = "backstage-reader"
  ManagedBy   = "PlatformTeam"
}

argocd_admin_role_name = "PlatformArgoCDAdmin"
argocd_admin_role_tags = {
  Integration = "argocd-admin"
  ManagedBy   = "PlatformTeam"
}
```

### Public endpoint allowlist

`cluster_endpoint_public_access_cidrs` restricts which IPv4 CIDR blocks can reach the **public** API endpoint. The default (`["0.0.0.0/0"]`) keeps the previous behaviour.

- It only affects the public endpoint; the private endpoint is not filtered by it.
- Keep `cluster_endpoint_private_access = true` when restricting, so nodes and in-VPC clients use the private endpoint. Restricting with the private endpoint disabled produces a warning.
- The list is replaced as a whole on every apply, so manual changes (for example with `aws eks update-cluster-config`) are reverted.
- Changing the list is an in-place update of the cluster (`EndpointAccessUpdate`), not a replacement. In tests on a small cluster it took between 45 seconds and 1 minute 16 seconds, with the cluster in `UPDATING` for roughly the first minute. Clients on the public endpoint can lose access while the new list is applied, and that happens before `describe-cluster` shows the new list. Clients on the private endpoint were not interrupted in those tests. Durations are indicative and may vary.

```hcl
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"] # NAT gateway of the management VPC
```

### Karpenter IAM

When `enable_karpenter = true`, the module uses the `terraform-aws-modules/eks/aws//modules/karpenter` submodule to create two IAM roles:

- **Controller role**: delivered to the Karpenter controller through EKS Pod Identity. It holds the EC2 permissions that Karpenter needs to launch, tag and terminate instances (`ec2:RunInstances`, `ec2:CreateFleet`, `ec2:TerminateInstances`, `ec2:DeleteLaunchTemplate`...), scoped by cluster and node pool tags.
- **Node role**: used by the instances that Karpenter launches. It only needs to join the cluster and pull images, so it only gets the submodule defaults (`AmazonEKSWorkerNodePolicy`, `AmazonEC2ContainerRegistryPullOnly`, `AmazonEKS_CNI_Policy`).

Keep the node role minimal: every pod that can reach the instance metadata service (IMDS) can use its credentials. To attach extra policies to the node role, create them outside the module and pass their ARNs in `karpenter_node_iam_role_additional_policies`.

The most common case is AWS Systems Manager (Session Manager, Run Command, Patch Manager) on the nodes. It needs `AmazonSSMManagedInstanceCore`, which the module no longer attaches by default:

```hcl
karpenter_node_iam_role_additional_policies = {
  AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
```

Only attach it if you use Systems Manager on the nodes: it also grants `ssm:GetParameter` and `ssm:GetParameters` on every Parameter Store parameter in the account, so any pod that can reach IMDS could read them. Workloads that need parameters (for example External Secrets) should use their own IAM role through IRSA or Pod Identity instead.

To attach more than one policy, add one entry per policy. Each key must be unique, and keep it stable: the submodule uses it to name the policy attachment, so renaming a key detaches and reattaches that policy. Values can be customer managed or AWS managed policy ARNs:

```hcl
karpenter_node_iam_role_additional_policies = {
  AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  MyNodeExtraPolicy            = aws_iam_policy.my_karpenter_node_extra.arn
  CloudWatchAgentServer        = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}
```

> [!NOTE]
> Earlier versions attached an `Ec2ExtraPolicy` to the node role with `ec2:RunInstances`, `ec2:DeleteLaunchTemplate` and `ec2:TerminateInstances`. It was removed because those are controller permissions. If you still need them on the node role, create the policy yourself and pass it under the `Ec2ExtraPolicy` key.
>
> `AmazonSSMManagedInstanceCore` is no longer attached by default either. To keep Session Manager access on Karpenter nodes, add it under the `AmazonSSMManagedInstanceCore` key as shown above; with the same key, Terraform keeps the existing attachment instead of recreating it.

## Basic Usage

### Module Usage

- **Variable Configuration**: Fill in the variables in the `variables.tf` file according to the specific requirements of your environment, such as the AWS region, _Kubernetes_ version, and VPC configuration.

  - For **VPC** configuration, there are two available methods: based on **ids** and based on **tags**.

    - Direct configuration with `vpc_id` and `subnet_ids`. The EKS will be attached to the provided resources. If this variables are provided, they will take precedence over the variables for configuration based on tags.

    - Configuration based on tags, with `vpc_tags` and `subnet_tags`. The module will search for the resources with the corresponding tags and values, and the EKS will be attached to the found resources. All provided tags must match. **Important**: When filtering subnets by tags, the module only considers private subnets (`tag:kubernetes.io/role/internal-elb = 1`).

      Example:

      ```terraform
      # Create the VPC first and add its vpc-id here
      vpc_id = "vpc-0123456789abcdef1"

      # If we don't want to use the VPC ID, we can search for a VPC
      # With the correct tag map. All tags must match. For example purposes we use Name, application and environment, but you can use whatever tag key you need.
      vpc_tags = {
        Name        = "vpc-name-here"
        application = "application-name-here"
        environment = "environment"
        other-tag   = "other-tag-value"
      }

      # For subnets, an analogous system is used.
      # If we know the subnet ids we want to use to attach the eks, we can reference them directly
      subnet_ids = ["subnet-0123456789abcdef1", "subnet-34567890abcdef123"]

      # If we don't know or don't want to use subnet ids, you can use a tag map. This map is only an example, you can use your own tag keys and values.
      subnet_tags = {
        custom-tag 	= "custom-value"
        application   = "application-name-here"
        Tier          = "Private"
        environment   = "environment-here"
      }

      ```

- **Terraform Execution**: Run `terraform init` and `terraform apply` to create and configure the EKS cluster. Terraform will manage the creation of resources on AWS based on the provided configuration.

- **Advanced Customization**: Adjust the configuration as needed, such as adding IAM users and roles, tweaking node settings, and enabling additional addons.

- **Scalability and Maintenance**: Utilize Terraform's capabilities to scale and maintain the EKS cluster easily as environment requirements evolve.

## File Structure

The module is organized with the following directory and file structure:

```
.
├── addons_locals.tf
├── checks_addons.tf
├── checks_endpoint.tf
├── data.tf
├── _examples
│   ├── with_import
│   ├── with_vpc
│   └── with_yaml_file
├── iam_alb.tf
├── iam_cloudwatch.tf
├── iam_ebs_csi_driver.tf
├── iam_efs_csi_driver.tf
├── iam_external_dns.tf
├── iam_parameter_store.tf
├── main.tf
├── outputs.tf
├── providers.tf
├── README.md
├── tests
├── variables.tf
└── versions.tf
```

- **`addons_locals.tf`**: Configuration file for local variables related to addons.
- **`checks_addons.tf`**: Configuration file for checking and validating addons.
- **`checks_endpoint.tf`**: Check that warns when the public endpoint is restricted while the private endpoint is disabled.
- **`data.tf`**: Data source definitions for retrieving existing information from the infrastructure.
- **`eks_prefix_delegation.tf`**: Configuration file for prefix delegation in EKS.
- **`_examples`**: Directory containing examples of module usage.
  - **`with_import`**: Example using module import.
  - **`with_vpc`**: Example integrating with an existing VPC.
  - **`with_yaml_file`**: Example utilizing a YAML file for configuration.
- **`iam_alb.tf`**: Configuration file for IAM roles related to Application Load Balancer (ALB).
- **`iam_cloudwatch.tf`**: Configuration file for IAM roles related to CloudWatch.
- **`iam_ebs_csi_driver.tf`**: Configuration file for IAM roles related to Elastic Block Store (EBS) CSI driver.
- **`iam_efs_csi_driver.tf`**: Configuration file for IAM roles related to Elastic File System (EFS) CSI driver.
- **`iam_external_dns.tf`**: Configuration file for IAM roles related to ExternalDNS.
- **`iam_parameter_store.tf`**: Configuration file for IAM roles related to Parameter Store.
- **`main.tf`**: Main Terraform configuration file where the primary resources and modules are defined.
- **`outputs.tf`**: Configuration file for defining Terraform outputs.
- **`providers.tf`**: Configuration file specifying Terraform providers and associated configurations.
- **`tests/`**: Offline tests (`terraform test` or `tofu test`, with mocked providers) for the public endpoint allowlist. Run them from the module directory after `terraform init -backend=false`.
- **`variables.tf`**: Configuration file containing variable definitions used in `main.tf` and modules.
- **`versions.tf`**: Configuration file specifying required Terraform and provider versions.
- **`README.md`**: Project documentation containing information on module usage, prerequisites, and a directory structure overview.
