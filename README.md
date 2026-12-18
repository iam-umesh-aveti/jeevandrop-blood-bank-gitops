# JeevanDrop

JeevanDrop is a blood donation web app. People can sign up, log in, register as blood donors and search for donors by blood group and city. It also has small health tools: a BMI calculator, a weight converter, a calorie calculator and a map of donation centres.

Built with PHP, Apache and MySQL, and deployed on Kubernetes (AWS EKS).

## Features

- Sign up and log in, with a logout button
- Donate blood: register your availability
- Find donor: search and view available donors
- BMI calculator, weight converter, calorie calculator
- Map of blood donation centres

## Project structure

    index.php            Login page
    index.html           Home page
    signup.php           Create an account
    donate-blood.php     Register as a donor
    find-donor.php       Search donors
    logout.php           End the session
    config.php           Database connection
    theme.css            Site-wide look and feel
    database/            MySQL image and starting data
    Dockerfile           Builds the web app image
    Jenkinsfile          CI pipeline

## How it is built and deployed

1. Code is pushed to this repository.
2. Jenkins checks out the code, runs a SonarQube scan, then builds Docker images and pushes them to Amazon ECR.
3. Argo CD watches the gitops repository and deploys the Kubernetes manifests to the cluster.
4. The app is reached through an ingress and a load balancer.

Related repositories:

- jeevandrop-blood-bank-app (this repo): application code and Jenkinsfile
- jeevandrop-blood-bank-gitops: Kubernetes manifests, Argo CD file and Terraform

## Run locally with Docker

    docker build -t jeevandrop:app .
    docker build -t jeevandrop:db ./database

Run the database container first, then the app container, and open the app in your browser. Use the settings in `compose.yml` if you prefer Docker Compose.

## Security notes

- This is a learning project. Do not use real personal data.
- Change the default database password before any real use.
- Never commit passwords, access keys or tokens.

