# IT Tools Frontend Deployment on AWS ECS

This project deploys a containerized frontend application on AWS using Terraform, Docker, Amazon ECS Fargate, and GitHub Actions.

The infrastructure is created with reusable Terraform modules. The application runs on Amazon ECS Fargate behind an Application Load Balancer. Docker images are stored in Amazon ECR, and GitHub Actions automates the infrastructure deployment and application deployment using OpenID Connect (OIDC). HTTPS is provided through AWS Certificate Manager, and Amazon CloudWatch collects application logs from the ECS tasks.

---

# Architecture Diagram

<p align="center">
  <img src="docs/architecture-diagram.png" alt="AWS Architecture Diagram" width="100%">
</p>

The architecture consists of a custom Amazon VPC in the **us-west-1** region with public and private subnets across two Availability Zones.

Users access the application using a custom domain. The external DNS provider points the domain to the Application Load Balancer.

The Application Load Balancer terminates HTTPS using AWS Certificate Manager and forwards traffic to Amazon ECS Fargate tasks running inside private subnets.

The ECS tasks pull Docker images from Amazon ECR and send application logs to Amazon CloudWatch. Outbound internet access is provided through a NAT Gateway.

Terraform stores its remote state inside Amazon S3 using native S3 state locking.

---

# HTTPS

The application is publicly available over HTTPS using AWS Certificate Manager (ACM) and an Application Load Balancer.

Application URL

```
https://tm.awstutorpro.com
```

<p align="center">
  <img src="docs/https.png" alt="HTTPS Application" width="100%">
</p>

---

# Health Check

The deployment workflow verifies that the application is healthy after each deployment by checking the `/health` endpoint.

Health Endpoint

```
https://tm.awstutorpro.com/health
```

<p align="center">
  <img src="docs/health-check.png" alt="Health Check" width="100%">
</p>

---

# GitHub Actions Workflows

This project uses four GitHub Actions workflows.

## 1. Build and Push Docker Image

Builds the Docker image.

Authenticates to AWS using GitHub OIDC.

Logs into Amazon ECR.

Builds the Docker image.

Pushes the Docker image to Amazon ECR.

<p align="center">
  <img src="docs/workflow-build-push.png" alt="Build and Push Docker Image Workflow" width="100%">
</p>

---

## 2. Deploy to ECS

Runs automatically after the **Build and Push Docker Image** workflow completes successfully.

Forces a new ECS deployment.

Waits until the ECS service becomes stable.

Verifies the application by checking the `/health` endpoint.

<p align="center">
  <img src="docs/workflow-deploy-ecs.png" alt="Deploy to ECS Workflow" width="100%">
</p>

---

## 3. Terraform Deploy

Initializes Terraform.

Checks Terraform formatting.

Validates the Terraform configuration.

Creates a Terraform execution plan.

Applies infrastructure changes.

<p align="center">
  <img src="docs/workflow-terraform-deploy.png" alt="Terraform Deploy Workflow" width="100%">
</p>

---

## 4. Terraform Destroy

Destroys all infrastructure created by Terraform.

Used to remove the AWS environment when it is no longer needed.

<p align="center">
  <img src="docs/workflow-terraform-destroy.png" alt="Terraform Destroy Workflow" width="100%">
</p>

---

# Local Setup

## Prerequisites

Docker

Git

Terraform

AWS CLI

Clone the repository.

```bash
git clone https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment.git

cd it-tools-ecs-deployment
```

Build the Docker image.

```bash
docker build -t it-tools-frontend .
```

Run the container.

```bash
docker run -p 8080:8080 it-tools-frontend
```

Verify the application.

```bash
curl http://localhost:8080/health
```

Open your browser.

```
http://localhost:8080
```

---

# Project Structure

```text
it-tools-ecs-deployment/
│
├── .github/
│   └── workflows/
│       ├── build-push.yml
│       ├── deploy.yml
│       ├── terraform.yml
│       └── terraform-destroy.yml
│
├── app/
│
├── docs/
│   ├── architecture-diagram.png
│   ├── github-oidc-trust-policy.json
│   ├── health-check.png
│   ├── https.png
│   ├── workflow-build-push.png
│   ├── workflow-deploy-ecs.png
│   ├── workflow-terraform-deploy.png
│   └── workflow-terraform-destroy.png
│
├── infra/
│   ├── backend.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── provider.tf
│   ├── variables.tf
│   │
│   └── modules/
│       ├── acm/
│       │   ├── main.tf
│       │   ├── outputs.tf
│       │   └── variables.tf
│       │
│       ├── alb/
│       │   ├── main.tf
│       │   ├── outputs.tf
│       │   └── variables.tf
│       │
│       ├── ecr/
│       │   ├── main.tf
│       │   ├── outputs.tf
│       │   └── variables.tf
│       │
│       ├── ecs/
│       │   ├── main.tf
│       │   ├── outputs.tf
│       │   └── variables.tf
│       │
│       └── vpc/
│           ├── main.tf
│           ├── outputs.tf
│           └── variables.tf
│
├── Dockerfile
├── nginx.conf
└── README.md
```

---

# Security

GitHub Actions authenticates to AWS using OpenID Connect (OIDC).

AWS Access Keys are never stored in GitHub.

Terraform state is stored remotely in Amazon S3.

Native S3 state locking prevents multiple Terraform deployments from running at the same time.

HTTPS is provided through AWS Certificate Manager.

ECS tasks run inside private subnets.

Security Groups restrict communication between the Application Load Balancer and the ECS tasks.

---

# Future Improvements

Blue Green deployments

Automatic image versioning

Multiple deployment environments

CloudWatch dashboards

Infrastructure security scanning

Container image scanning