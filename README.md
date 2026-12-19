# JeevanDrop: setup guide

JeevanDrop is a blood donation web app (PHP, Apache, MySQL) running on Kubernetes (AWS EKS). This guide sets up everything from an empty AWS account to a working CI/CD pipeline. Follow the parts in order.

## Repositories

| Repository | What it holds |
|------------|---------------|
| `jeevandrop-blood-bank-app` | Website code, Dockerfile and Jenkinsfile |
| `jeevandrop-blood-bank-gitops` | Kubernetes manifests, the Argo CD file, and the `terraform/` folder |

## How it fits together

1. Terraform (or eksctl) creates the network and the EKS cluster.
2. Argo CD runs in the cluster and deploys whatever is in the gitops repo.
3. Jenkins builds the app image and pushes it to Amazon ECR.
4. Kubernetes pulls the image from ECR and runs it.

Placeholders in `<angle brackets>` must be replaced with your own values. Never commit passwords, tokens or access keys. See [SECRETS.md](SECRETS.md).

---

# Part 1: GitOps repo and EKS cluster

All commands run on an admin machine or server with the AWS CLI configured (an IAM role is best).

## Step 1: Get the gitops repo

    git clone https://github.com/iam-umesh-aveti/jeevandrop-blood-bank-gitops.git
    cd jeevandrop-blood-bank-gitops

Layout of the repo:

    argocd/application.yaml   the Argo CD application
    terraform/                EKS infrastructure (Terraform files and final_eks.yml)
    *.yaml                    Kubernetes manifests (repo root)

Argo CD only reads the files at the repo root, so it ignores the `terraform/` folder.

## Step 2: Install the tools

kubectl (always needed):

    curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    sudo install -m 0755 kubectl /usr/local/bin/kubectl
    kubectl version --client

Terraform (only for Option 1 in Step 3):

    sudo dnf install -y dnf-plugins-core
    sudo dnf config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
    sudo dnf install -y terraform
    terraform -version

eksctl (only for Option 2 in Step 3):

    curl -sL "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$(uname -s)_amd64.tar.gz" | tar xz -C /tmp
    sudo mv /tmp/eksctl /usr/local/bin
    eksctl version

## Step 3: Create the EKS cluster (choose ONE option)

There are two ways to create the cluster in the `terraform/` folder. Use one of them, not both, or you will create two clusters and pay for both.

    cd terraform

**Option 1: Terraform (the `.tf` files)**

Uses `providers.tf`, `variables.tf`, `network.tf`, `security.tf`, `iam.tf`, `eks.tf`, `ebs-csi.tf` and `outputs.tf`.

    terraform init
    terraform validate
    terraform plan
    terraform apply

Type `yes` when asked. It takes about 15 minutes. The EC2 key pair named in `variables.tf` (`nv-key` by default) must already exist.

**Option 2: eksctl (`final_eks.yml`)**

    eksctl create cluster -f final_eks.yml

Check the cluster name and region inside `final_eks.yml` and use the same values in Step 4.

## Step 4: Connect kubectl to the cluster

    aws eks update-kubeconfig --name my-eks-cluster --region us-east-1
    kubectl get nodes

Use your own cluster name if it is different.

## Step 5: Install cluster add-ons

Metrics Server (needed by the HPA):

    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

Traefik ingress controller (needs Helm):

    curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
    helm repo add traefik https://traefik.github.io/charts
    helm repo update
    helm install traefik traefik/traefik -n traefik --create-namespace
    kubectl -n traefik get svc traefik

The `EXTERNAL-IP` of the Traefik service is the address of your site. It creates an AWS load balancer, which costs money. Remove it with `helm uninstall traefik -n traefik` when you are done.

---


# Part 2: Argo CD

## Step 1: Install Argo CD

    kubectl create namespace argocd
    kubectl apply -n argocd --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
    kubectl -n argocd get pods

Wait until all pods are `Running`.

## Step 2: Get the admin password

    kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d; echo

## Step 3: Open the Argo CD web page

    kubectl -n argocd port-forward --address 0.0.0.0 svc/argocd-server 8081:443

Open `https://<SERVER-PUBLIC-IP>:8081` and log in as `admin` with the password from Step 2. Open port 8081 in the security group for your own IP only, and close it when finished.

## Step 4: Connect the gitops repo

In Argo CD go to **Settings -> Repositories -> Connect Repo**:

- Connection method: **HTTPS**
- Repository URL: `https://github.com/iam-umesh-aveti/jeevandrop-blood-bank-gitops.git`
- Username: your GitHub username
- Password: a GitHub personal access token with read access to this repo

Click **Connect**. The status should show **Successful**.

## Step 5: Create the application

    kubectl apply -f argocd/application.yaml
    kubectl -n default get pods -w

The application is named `jeevandrop-bankapplication`, auto-sync is on, and it deploys the manifests in the repo root.

## Step 6: Open the site (through the Ingress)

The site is reached through the Ingress, which sends traffic to the app. Check that it has an address:

    kubectl -n default get ingress bank-ingress

Copy the value in the `ADDRESS` column (an AWS load balancer name ending in `elb.amazonaws.com`) and open it in your browser:

    http://<INGRESS-ADDRESS>

The root address redirects to `/index.html`, the JeevanDrop home page.

### See it in Argo CD

1. Open Argo CD and click the application `jeevandrop-bankapplication`.
2. In the resource tree, find `bank-ingress` and check that its status is **Healthy**.
3. Click `bank-ingress` to see its details and its address. The application card and the ingress node can also show a small link icon that opens the site.

If the address column is empty, the ingress controller (Traefik) isn't ready yet. Check it with `kubectl -n traefik get svc traefik`, and wait a few minutes for the load balancer to start.

### Screenshots

Screenshots of the running application are in [docs/JeevanDrop_app_snapshots.pdf](https://github.com/iam-umesh-aveti/jeevandrop-blood-bank-app/blob/main/docs/JeevanDrop_app_snapshots.pdf).

# Part 3: CI server (Jenkins, Docker, Git, SonarQube)

Use one Amazon Linux 2023 server (EC2). Recommended size: t3.large (2 vCPU, 8 GB RAM) or bigger, because Jenkins and SonarQube run together. Run every command by copy and paste.

## Step 1: Open the ports

In the server's security group, allow these inbound ports **from your own IP only**. Do not open them to 0.0.0.0/0.

| Port | Used for |
|------|----------|
| 22   | SSH      |
| 8080 | Jenkins  |
| 9000 | SonarQube |

## Step 2: Update the server and install Git, Docker and Java

    sudo dnf update -y
    sudo dnf install -y git docker java-21-amazon-corretto nodejs

Node.js is needed for SonarQube's JavaScript analysis.

## Step 3: Start Docker

    sudo systemctl enable --now docker
    sudo usermod -aG docker ec2-user
    docker --version
    git --version

## Step 4: Install Jenkins

    sudo wget -O /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
    sudo rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
    sudo dnf install -y jenkins
    sudo systemctl enable --now jenkins
    sudo systemctl status jenkins

Let Jenkins use Docker, then restart it:

    sudo usermod -aG docker jenkins
    sudo systemctl restart jenkins

## Step 5: Get the Jenkins admin password

    sudo cat /var/lib/jenkins/secrets/initialAdminPassword

1. Open `http://<SERVER-PUBLIC-IP>:8080` in your browser.
2. Paste the password from the command above.
3. Click **Install suggested plugins**.
4. Create your admin user.

## Step 6: Install the Jenkins plugins

Go to **Manage Jenkins -> Plugins -> Available plugins**, install these and restart Jenkins:

- SonarQube Scanner
- Pipeline (usually installed already)
- Git (usually installed already)

## Step 7: Run SonarQube

SonarQube needs this system setting first:

    sudo sysctl -w vm.max_map_count=262144
    echo "vm.max_map_count=262144" | sudo tee /etc/sysctl.d/99-sonarqube.conf

Then start it:

    docker run -d --name sonarqube --restart unless-stopped -p 9000:9000 sonarqube:lts-community

Wait about two minutes, then open `http://<SERVER-PUBLIC-IP>:9000`.

- Default login: `admin` / `admin`
- SonarQube asks you to change the password. Do it now.

Check it started:

    docker logs -f sonarqube

Press Ctrl+C to stop reading the logs. The line "SonarQube is operational" means it is ready.

## Step 8: Create a SonarQube token

1. In SonarQube, click your user icon -> **My Account -> Security**.
2. Under **Generate Tokens**, enter a name (for example `jenkins`), click **Generate**.
3. Copy the token now. It is shown only once. Never put it in Git.

## Step 9: Connect Jenkins to SonarQube

1. **Manage Jenkins -> Credentials -> System -> Global credentials -> Add Credentials**
   - Kind: **Secret text**
   - Secret: the token from Step 7
   - ID: `sonartoken`
2. **Manage Jenkins -> System -> SonarQube servers -> Add SonarQube**
   - Name: `mysonarqube`
   - Server URL: `http://<SERVER-PRIVATE-IP>:9000`
   - Server authentication token: select `sonartoken`
   - Click **Save**.
3. **Manage Jenkins -> Tools -> SonarQube Scanner installations -> Add**
   - Name: `SonarScanner`
   - Tick **Install automatically**, then **Save**.

## Step 10: Create the SonarQube webhook (needed for the quality gate)

Without this, the pipeline stage `waitForQualityGate` waits forever.

1. In SonarQube, go to **Administration -> Configuration -> Webhooks -> Create**.
2. Fill in:
   - Name: `jenkins`
   - URL: `http://<SERVER-PRIVATE-IP>:8080/sonarqube-webhook/`
   - Secret: leave empty for practice
3. Click **Create**.

Keep the slash at the end of the URL.

If Jenkins and SonarQube run on the same server, you can use `http://localhost:8080/sonarqube-webhook/` only if SonarQube runs outside Docker. Because SonarQube runs in Docker here, use the server's private IP.

## Step 11: Check everything

    docker ps
    sudo systemctl is-active jenkins

You should see the `sonarqube` container running and Jenkins `active`.

---

# Part 4: Connect Jenkins to AWS ECR (IAM role, no access keys)

Give the Jenkins server an IAM role, so no AWS keys are stored anywhere.

## Step 1: Create the ECR repository

    aws ecr create-repository --repository-name jeevandropbank --region us-east-1

The pipeline pushes two tags to this repository: `app` and `db`.

## Step 2: Create the IAM role for the Jenkins server

In the AWS console go to **IAM -> Roles -> Create role**:

1. Trusted entity: **AWS service**, use case **EC2**.
2. Permissions: attach **AmazonEC2ContainerRegistryPowerUser** (can push and pull images).
3. Role name: `jenkins-ecr-access`.

## Step 3: Attach the role to the Jenkins server

**EC2 -> select the Jenkins server -> Actions -> Security -> Modify IAM role -> choose `jenkins-ecr-access` -> Update IAM role.**

## Step 4: Test it on the server

    aws sts get-caller-identity
    aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com

`get-caller-identity` should show the `jenkins-ecr-access` role, and the login should print `Login Succeeded`.

## Step 5: Use it in the pipeline

The Jenkinsfile logs in and pushes like this:

    aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com
    docker build -t <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/jeevandropbank:app .
    docker push <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/jeevandropbank:app

The EKS nodes already have read access to ECR through the node role created by Terraform, so the cluster can pull the images.

## Secrets

How passwords, tokens and keys are handled in this project is explained in [SECRETS.md](SECRETS.md).
