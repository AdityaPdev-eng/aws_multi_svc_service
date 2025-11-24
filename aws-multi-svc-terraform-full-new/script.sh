#!/bin/bash
sleep 30
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
# Install Nginx
sudo DEBIAN_FRONTEND=noninteractive apt-get install  nginx -y
systemctl enable nginx
systemctl start nginx


mkdir -p /var/www/html/nginx
echo "Hello from my /nginx path" | sudo tee /var/www/html/nginx/index.html
echo "Hello from my / path" | sudo tee /var/www/html/index.html

# Prevent interactive prompts


# Update system
apt-get update -y


# Install required dependencies
apt-get install -y \
  apt-transport-https \
  ca-certificates \
  curl \
  gnupg \
  lsb-release \
  software-properties-common

# Create keyrings directory
install -m 0755 -d /etc/apt/keyrings

# Add Docker GPG key (force overwrite if exists)
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

# Add Docker repo (overwrite if exists)
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

# Update & Install Docker packages
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Enable & Start Docker
systemctl enable docker
systemctl start docker
cat <<'EOF' | sudo tee /etc/nginx/sites-available/default
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    root /var/www/html;
    index index.html;
    server_name _;

    location / {
        root /var/www/html;
        index index.html;
    }

    location /nginx/ {
        root /var/www/html/;
        index index.html;
    }

    location /docker/ {
        proxy_pass http://127.0.0.1:3001/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection keep-alive;
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
    }
}


EOF
systemctl enable nginx
systemctl restart nginx
# sudo nginx -t   # check syntax
# sudo systemctl reload nginx


# Run Node.js container
 docker run -d --restart unless-stopped --name node-on-ec2 -p 3001:3000 \
  public.ecr.aws/docker/library/node:18-alpine \
  sh -c "node -e \"require('http').createServer((_,r)=>r.end('Hello from EC2 Docker private')).listen(3000)\""




