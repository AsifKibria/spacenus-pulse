# GPU Server Architecture for ML Inference

## Overview

Building a local GPU server (128GB RAM, 7TB storage, 1Gbps internet) in Germany that:
- Allows multiple colleagues to share resources with limits
- GPU allocated on-demand (not locked to one user)
- Processes inference jobs triggered from AWS
- Integrates with AWS S3 and event-driven architecture

---

## 1. Infrastructure Layer (Virtualization & Resource Sharing)

### Recommended: Kubernetes + NVIDIA GPU Operator

**Why Kubernetes?**
- Shared resources (CPU/RAM/Disk) with per-user limits
- GPU on-demand - Only allocated when requested, automatically released after job
- Multi-tenancy via namespaces
- Resource quotas per colleague
- Dynamic GPU scheduling (not locked to VMs)

**Example Resource Quota per Colleague:**
```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: colleague-a-quota
  namespace: colleague-a
spec:
  hard:
    requests.cpu: "16"
    requests.memory: 32Gi
    requests.nvidia.com/gpu: "1"  # Can request GPU when needed
    persistentvolumeclaims: "5"
```

### Alternative Options

**Option 1: Docker Swarm + GPU Scheduling**
- Simpler than K8s
- GPU shared via Docker resource constraints
- Less overhead, easier learning curve

**Option 2: Proxmox VE**
- Full VM isolation
- GPU passthrough (locks GPU to one VM - not ideal for your use case)
- Better for complete isolation needs

**Option 3: Docker Compose + JupyterHub**
- Lightweight
- Good for notebook-based workflows
- Manual resource management

---

## 2. Network Access Management

### Challenge
Server is on **local network** (not datacenter) - How do colleagues access it?

### Recommended: Tailscale/WireGuard VPN

```
Internet → VPN Tunnel → Local Network (10.0.0.x)
                       ↓
           Your Server: 10.0.0.50
           - Kubernetes API: 10.0.0.50:6443
           - SSH: 10.0.0.50:22
           - Dashboards: 10.0.0.50:8080
```

**Setup Steps:**
1. Install Tailscale on server: `curl -fsSL https://tailscale.com/install.sh | sh`
2. Start Tailscale: `sudo tailscale up`
3. Colleagues install Tailscale client
4. Server gets stable IP: `100.64.x.x`
5. Access via: `ssh user@100.64.x.x`

**Benefits:**
- Secure, encrypted tunnel
- No port forwarding needed
- Works from anywhere
- Simple access control
- Free for personal use (up to 100 devices)

### Alternative: Cloudflare Tunnel

```
Your Server → Cloudflare Tunnel → Internet
Colleagues → https://ml-server.yourname.com → Your Server
```

**Setup:**
```bash
# Install cloudflared
curl -L https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -o cloudflared
sudo mv cloudflared /usr/local/bin/
sudo chmod +x /usr/local/bin/cloudflared

# Authenticate and create tunnel
cloudflared tunnel login
cloudflared tunnel create ml-server
cloudflared tunnel route dns ml-server ml-server.yourname.com
```

**Benefits:**
- No VPN client needed
- Zero port forwarding
- DDoS protection
- Access via HTTPS

### Not Recommended: Direct Port Forwarding
- Exposes SSH publicly (security risk)
- Requires dynamic DNS management
- Limited flexibility

---

## 3. Application Architecture

### System Components

```
┌─────────────────────────────────────────┐
│  Your Home/Office Network (Germany)     │
│                                         │
│  ┌──────────────────────────────────┐  │
│  │  GPU Server (10.0.0.50)          │  │
│  │  - K8s/Docker                    │  │
│  │  - NVIDIA GPU Operator           │  │
│  │  - VPN (Tailscale)               │  │
│  │  - Worker App (polls AWS)        │  │
│  └──────────────────────────────────┘  │
│           ↕ (VPN Access)                │
└─────────────────────────────────────────┘
           ↕ (Internet - Outbound only)
┌─────────────────────────────────────────┐
│  AWS Cloud                              │
│  - SQS (Job Queue)                      │
│  - S3 (Input .tiff + Output results)    │
│  - DynamoDB (Job status tracking)       │
│  - ElastiCache Redis (Optional)         │
└─────────────────────────────────────────┘
```

### Data Flow

```
1. AWS Backend writes job → SQS/Redis
2. Local Worker App polls queue
3. Worker downloads .tiff from S3
4. Worker triggers model script (uses GPU)
5. Model executes (separate scripts per model)
6. Worker uploads results to S3
7. Worker updates job status (completed/failed)
```

---

## 4. Job Queue Options

### Option A: AWS SQS + DynamoDB (Recommended)

**Architecture:**
```
Backend → SQS (job queue) → Worker polls → Process → S3 + DynamoDB
```

**Job Message Schema (SQS):**
```json
{
  "job_id": "uuid-1234",
  "model_name": "segmentation-v1",
  "model_version": "1.2.3",
  "input_s3_path": "s3://bucket/input/image.tiff",
  "output_s3_path": "s3://bucket/output/results/",
  "status": "queued",
  "created_at": "2025-09-30T10:00:00Z",
  "metadata": {
    "priority": "high",
    "timeout": 3600
  }
}
```

**Status Tracking (DynamoDB):**
```json
{
  "job_id": "uuid-1234",
  "status": "queued|running|completed|failed",
  "started_at": "timestamp",
  "completed_at": "timestamp",
  "error_message": "if failed",
  "result_s3_path": "s3://..."
}
```

**Pros:**
- Fully managed (no server maintenance)
- Reliable, durable
- Pay-per-use
- Built-in retry logic

**Cons:**
- Polling overhead (check every 5-20 seconds)
- Not real-time

### Option B: Redis (ElastiCache) + Pub/Sub

**Architecture:**
```
Backend → Redis Stream/List → Worker subscribes → Process → S3 + Redis
```

**Redis Structure:**
```python
# Job queue (Redis Stream)
XADD jobs * job_id uuid-1234 model segmentation-v1 ...

# Status tracking (Redis Hash)
HSET job:uuid-1234 status running started_at 1234567890
```

**Pros:**
- In-memory (very fast)
- Real-time notifications (pub/sub)
- Low latency (<10ms)

**Cons:**
- Need to manage persistence
- More complex than SQS

### Option C: EventBridge + Lambda + SQS

**Architecture:**
```
Backend → EventBridge event → SQS (filtered) → Worker → S3 + EventBridge completion
```

**Pros:**
- True event-driven
- Decoupled components
- Scalable

**Cons:**
- More AWS services involved
- Higher complexity

---

## 5. Worker Application Design

### Responsibilities
1. Poll/subscribe to job queue
2. Download input data from S3
3. Execute appropriate model script
4. Monitor script execution
5. Upload results to S3
6. Update job status

### Python Implementation Outline

```python
import boto3
import subprocess
import json
from pathlib import Path

class WorkerApp:
    def __init__(self):
        self.sqs = boto3.client('sqs')
        self.s3 = boto3.client('s3')
        self.dynamodb = boto3.resource('dynamodb')
        self.queue_url = 'https://sqs.region.amazonaws.com/account/queue'
        self.status_table = self.dynamodb.Table('job_status')

    def poll_queue(self):
        """Poll SQS for new jobs"""
        while True:
            messages = self.sqs.receive_message(
                QueueUrl=self.queue_url,
                MaxNumberOfMessages=1,
                WaitTimeSeconds=20  # Long polling
            )

            if 'Messages' in messages:
                for msg in messages['Messages']:
                    self.process_job(msg)

    def process_job(self, message):
        """Process a single job"""
        job = json.loads(message['Body'])
        job_id = job['job_id']

        try:
            # Update status: running
            self.update_status(job_id, 'running')

            # Download input from S3
            local_input = self.download_from_s3(job['input_s3_path'])

            # Execute model script
            output_path = self.execute_model(
                job['model_name'],
                local_input,
                job_id
            )

            # Upload results to S3
            result_s3_path = self.upload_to_s3(
                output_path,
                job['output_s3_path']
            )

            # Update status: completed
            self.update_status(job_id, 'completed', result_s3_path)

            # Delete message from queue
            self.sqs.delete_message(
                QueueUrl=self.queue_url,
                ReceiptHandle=message['ReceiptHandle']
            )

        except Exception as e:
            self.update_status(job_id, 'failed', error=str(e))

    def execute_model(self, model_name, input_path, job_id):
        """Execute model-specific script"""
        # Each model has its own execution script
        script_map = {
            'segmentation-v1': './models/segmentation/run.sh',
            'classification-v2': './models/classification/run.sh',
        }

        script = script_map.get(model_name)
        if not script:
            raise ValueError(f"Unknown model: {model_name}")

        # Execute script (passes GPU automatically if available)
        result = subprocess.run(
            [script, input_path, f"output/{job_id}"],
            capture_output=True,
            check=True
        )

        return f"output/{job_id}"

    def update_status(self, job_id, status, result_path=None, error=None):
        """Update job status in DynamoDB"""
        item = {
            'job_id': job_id,
            'status': status,
            'updated_at': str(datetime.now())
        }
        if result_path:
            item['result_s3_path'] = result_path
        if error:
            item['error_message'] = error

        self.status_table.put_item(Item=item)
```

### Deployment (Docker)
```dockerfile
FROM nvidia/cuda:12.0-runtime-ubuntu22.04

RUN apt-get update && apt-get install -y python3 python3-pip
COPY requirements.txt .
RUN pip3 install -r requirements.txt

COPY worker.py /app/
COPY models/ /app/models/

CMD ["python3", "/app/worker.py"]
```

---

## 6. Implementation Phases

### Phase 1: Basic Setup (Week 1)
1. Install Ubuntu Server on GPU machine
2. Install Docker + NVIDIA Container Toolkit
   ```bash
   # Install Docker
   curl -fsSL https://get.docker.com -o get-docker.sh
   sh get-docker.sh

   # Install NVIDIA Container Toolkit
   distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
   curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
   curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | \
     sudo tee /etc/apt/sources.list.d/nvidia-docker.list
   sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit
   sudo systemctl restart docker
   ```

3. Install Tailscale for VPN
   ```bash
   curl -fsSL https://tailscale.com/install.sh | sh
   sudo tailscale up
   ```

4. Test GPU in Docker
   ```bash
   docker run --rm --gpus all nvidia/cuda:12.0-base nvidia-smi
   ```

### Phase 2: AWS Integration (Week 1-2)
1. Create SQS queue for jobs
2. Create DynamoDB table for status
3. Create S3 buckets (input/output)
4. Set up IAM role for worker app
5. Develop & test worker application locally

### Phase 3: Multi-User Access (Week 2-3)

**Simple Approach (Docker Compose):**
```yaml
version: '3.8'
services:
  colleague-a:
    image: jupyter/tensorflow-notebook
    volumes:
      - ./data/colleague-a:/home/jovyan/work
    ports:
      - "8888:8888"
    deploy:
      resources:
        limits:
          cpus: '8'
          memory: 16G
        reservations:
          devices:
            - driver: nvidia
              count: 1
              capabilities: [gpu]
```

**Advanced Approach (Kubernetes):**
```bash
# Install K3s (lightweight Kubernetes)
curl -sfL https://get.k3s.io | sh -

# Install NVIDIA GPU Operator
kubectl apply -f https://raw.githubusercontent.com/NVIDIA/gpu-operator/master/deployments/gpu-operator.yaml

# Create namespace per colleague
kubectl create namespace colleague-a
kubectl create namespace colleague-b

# Apply resource quotas
kubectl apply -f colleague-a-quota.yaml
```

### Phase 4: Production Hardening (Week 3-4)
1. Set up monitoring (Prometheus + Grafana)
2. Add logging (ELK or CloudWatch)
3. Implement health checks
4. Add alerting for failures
5. Create backup strategy
6. Document for colleagues

---

## 7. Cost Estimates

### AWS Services (Monthly)
- **SQS**: ~$0.50 (first 1M requests free)
- **DynamoDB**: ~$1-5 (on-demand pricing)
- **S3**: ~$10-50 (depends on storage)
- **Data Transfer OUT**: ~$10-50 (to Germany)
- **Total AWS**: ~$20-100/month

### VPN
- **Tailscale**: Free (up to 100 devices, 3 users)
- **Cloudflare Tunnel**: Free

### Local Infrastructure
- Electricity for GPU server: ~€50-150/month (depends on usage)

---

## 8. Security Considerations

1. **VPN Access**: Use Tailscale ACLs to restrict access
2. **AWS Credentials**: Use IAM roles with least privilege
3. **S3 Buckets**: Enable versioning and encryption
4. **GPU Server**: Regular security updates, firewall rules
5. **Model Scripts**: Isolate in containers, no direct system access

---

## 9. Next Steps / Decision Points

### Decisions Needed:
1. **Virtualization**: Start with Docker or go straight to Kubernetes?
2. **VPN**: Tailscale (easier) or Cloudflare Tunnel (more features)?
3. **Queue**: SQS (managed) or Redis (faster)?
4. **Job Volume**: Expected jobs per day? (affects architecture)
5. **Model Count**: How many different models? (affects worker design)

### Recommended Starting Point:
- **Infrastructure**: Docker + NVIDIA runtime
- **Access**: Tailscale VPN
- **Queue**: AWS SQS + DynamoDB
- **Worker**: Python app in Docker container
- **Scale later**: Migrate to K8s when needed

---

## 10. Resources & References

### Documentation
- [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)
- [Kubernetes GPU Scheduling](https://kubernetes.io/docs/tasks/manage-gpus/scheduling-gpus/)
- [Tailscale Setup](https://tailscale.com/kb/1017/install/)
- [AWS SQS Python](https://boto3.amazonaws.com/v1/documentation/api/latest/guide/sqs.html)

### Example Projects
- [Kubeflow](https://www.kubeflow.org/) - ML on Kubernetes
- [Ray](https://www.ray.io/) - Distributed ML workloads
- [MLflow](https://mlflow.org/) - ML lifecycle management