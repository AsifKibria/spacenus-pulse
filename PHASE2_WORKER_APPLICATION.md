# Phase 2: Worker Application - AWS-Integrated Inference System

## Goal
Build a worker application that:
- Runs on the GPU server (as one of the "users")
- Polls AWS for inference jobs (SQS or Redis)
- Downloads data from S3 (.tiff images)
- Triggers model-specific scripts
- Uploads results back to S3
- Updates job status in AWS

---

## Architecture Overview

```
┌─────────────────────────────────────┐
│  AWS Cloud                          │
│                                     │
│  Backend API                        │
│       ↓                             │
│  [SQS Queue] ← Job messages         │
│       ↓                             │
│  [S3 Bucket]                        │
│    - input/*.tiff                   │
│    - output/*                       │
│       ↓                             │
│  [DynamoDB]                         │
│    - job_status table               │
└─────────────────────────────────────┘
            ↕ Internet
┌─────────────────────────────────────┐
│  GPU Server (Germany)               │
│                                     │
│  Namespace: inference-worker        │
│    ┌─────────────────────────────┐ │
│    │ Worker Application (Python) │ │
│    │  - Polls SQS every 10s      │ │
│    │  - Downloads from S3        │ │
│    │  - Executes model scripts   │ │
│    │  - Uploads results          │ │
│    │  - Updates DynamoDB         │ │
│    └─────────────────────────────┘ │
│           ↓ Triggers                │
│    ┌─────────────────────────────┐ │
│    │ Model Scripts               │ │
│    │  - /models/segmentation/    │ │
│    │  - /models/classification/  │ │
│    │  - /models/detection/       │ │
│    └─────────────────────────────┘ │
└─────────────────────────────────────┘
```

---

## AWS Setup (Before Building Worker)

### Step 1: Create SQS Queue

**Via AWS Console:**
1. Go to SQS → Create queue
2. Name: `ml-inference-jobs`
3. Type: Standard
4. Visibility timeout: 3600 seconds (1 hour - for long jobs)
5. Message retention: 4 days
6. Create queue

**Via AWS CLI:**
```bash
aws sqs create-queue \
  --queue-name ml-inference-jobs \
  --attributes VisibilityTimeout=3600,MessageRetentionPeriod=345600

# Note the Queue URL
export QUEUE_URL=$(aws sqs get-queue-url --queue-name ml-inference-jobs --query 'QueueUrl' --output text)
```

### Step 2: Create DynamoDB Table

**Via AWS Console:**
1. Go to DynamoDB → Create table
2. Table name: `ml_job_status`
3. Partition key: `job_id` (String)
4. Sort key: None
5. Settings: On-demand (pay per request)
6. Create table

**Via AWS CLI:**
```bash
aws dynamodb create-table \
  --table-name ml_job_status \
  --attribute-definitions AttributeName=job_id,AttributeType=S \
  --key-schema AttributeName=job_id,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

### Step 3: Create S3 Buckets

```bash
# Bucket for input data
aws s3 mb s3://ml-inference-inputs

# Bucket for output results
aws s3 mb s3://ml-inference-outputs

# Enable versioning (recommended)
aws s3api put-bucket-versioning \
  --bucket ml-inference-inputs \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-versioning \
  --bucket ml-inference-outputs \
  --versioning-configuration Status=Enabled
```

### Step 4: Create IAM User/Role for Worker

**Create IAM Policy:**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "SQSAccess",
      "Effect": "Allow",
      "Action": [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes"
      ],
      "Resource": "arn:aws:sqs:*:*:ml-inference-jobs"
    },
    {
      "Sid": "S3InputRead",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::ml-inference-inputs",
        "arn:aws:s3:::ml-inference-inputs/*"
      ]
    },
    {
      "Sid": "S3OutputWrite",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::ml-inference-outputs/*"
    },
    {
      "Sid": "DynamoDBAccess",
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem",
        "dynamodb:UpdateItem",
        "dynamodb:GetItem"
      ],
      "Resource": "arn:aws:dynamodb:*:*:table/ml_job_status"
    }
  ]
}
```

**Create IAM User:**
```bash
# Create user
aws iam create-user --user-name ml-inference-worker

# Attach policy
aws iam put-user-policy \
  --user-name ml-inference-worker \
  --policy-name MLInferenceWorkerPolicy \
  --policy-document file://worker-policy.json

# Create access keys
aws iam create-access-key --user-name ml-inference-worker
# Save the AccessKeyId and SecretAccessKey
```

---

## Worker Application Implementation

### Directory Structure

```
inference-worker/
├── worker.py                 # Main worker application
├── config.py                 # Configuration
├── models/                   # Model-specific scripts
│   ├── segmentation/
│   │   ├── run.sh
│   │   └── model.py
│   ├── classification/
│   │   ├── run.sh
│   │   └── model.py
│   └── detection/
│       ├── run.sh
│       └── model.py
├── requirements.txt
├── Dockerfile
└── kubernetes/
    ├── namespace.yaml
    ├── secret.yaml
    └── deployment.yaml
```

### 1. Configuration (`config.py`)

```python
import os
from dataclasses import dataclass

@dataclass
class Config:
    # AWS Configuration
    AWS_REGION: str = os.getenv('AWS_REGION', 'eu-central-1')
    SQS_QUEUE_URL: str = os.getenv('SQS_QUEUE_URL')
    S3_INPUT_BUCKET: str = os.getenv('S3_INPUT_BUCKET', 'ml-inference-inputs')
    S3_OUTPUT_BUCKET: str = os.getenv('S3_OUTPUT_BUCKET', 'ml-inference-outputs')
    DYNAMODB_TABLE: str = os.getenv('DYNAMODB_TABLE', 'ml_job_status')

    # Worker Configuration
    POLL_INTERVAL_SECONDS: int = int(os.getenv('POLL_INTERVAL_SECONDS', '10'))
    MAX_MESSAGES: int = int(os.getenv('MAX_MESSAGES', '1'))
    VISIBILITY_TIMEOUT: int = int(os.getenv('VISIBILITY_TIMEOUT', '3600'))

    # Local Storage
    WORK_DIR: str = os.getenv('WORK_DIR', '/tmp/inference-jobs')
    MODEL_SCRIPTS_DIR: str = os.getenv('MODEL_SCRIPTS_DIR', '/app/models')

    # Logging
    LOG_LEVEL: str = os.getenv('LOG_LEVEL', 'INFO')

config = Config()
```

### 2. Main Worker (`worker.py`)

```python
#!/usr/bin/env python3

import boto3
import json
import logging
import os
import subprocess
import time
from datetime import datetime
from pathlib import Path
from typing import Dict, Optional
from config import config

# Set up logging
logging.basicConfig(
    level=config.LOG_LEVEL,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

class InferenceWorker:
    def __init__(self):
        """Initialize AWS clients and work directory"""
        self.sqs = boto3.client('sqs', region_name=config.AWS_REGION)
        self.s3 = boto3.client('s3', region_name=config.AWS_REGION)
        self.dynamodb = boto3.resource('dynamodb', region_name=config.AWS_REGION)
        self.status_table = self.dynamodb.Table(config.DYNAMODB_TABLE)

        # Create work directory
        Path(config.WORK_DIR).mkdir(parents=True, exist_ok=True)

        logger.info(f"Worker initialized. Polling queue: {config.SQS_QUEUE_URL}")

    def poll_queue(self):
        """Main polling loop"""
        logger.info("Starting polling loop...")

        while True:
            try:
                # Receive messages from SQS
                response = self.sqs.receive_message(
                    QueueUrl=config.SQS_QUEUE_URL,
                    MaxNumberOfMessages=config.MAX_MESSAGES,
                    WaitTimeSeconds=20,  # Long polling
                    VisibilityTimeout=config.VISIBILITY_TIMEOUT
                )

                if 'Messages' in response:
                    for message in response['Messages']:
                        self.process_message(message)
                else:
                    logger.debug("No messages in queue")
                    time.sleep(config.POLL_INTERVAL_SECONDS)

            except Exception as e:
                logger.error(f"Error in polling loop: {e}", exc_info=True)
                time.sleep(30)  # Back off on error

    def process_message(self, message: Dict):
        """Process a single SQS message"""
        try:
            # Parse job details
            job = json.loads(message['Body'])
            job_id = job['job_id']

            logger.info(f"Processing job {job_id}")

            # Update status: running
            self.update_status(job_id, 'running', started_at=datetime.utcnow().isoformat())

            # Create job-specific work directory
            job_dir = Path(config.WORK_DIR) / job_id
            job_dir.mkdir(exist_ok=True)

            # Download input data from S3
            input_path = self.download_input(job, job_dir)

            # Execute model inference
            output_path = self.execute_inference(job, input_path, job_dir)

            # Upload results to S3
            result_s3_path = self.upload_results(job, output_path)

            # Update status: completed
            self.update_status(
                job_id,
                'completed',
                completed_at=datetime.utcnow().isoformat(),
                result_s3_path=result_s3_path
            )

            # Delete message from queue
            self.sqs.delete_message(
                QueueUrl=config.SQS_QUEUE_URL,
                ReceiptHandle=message['ReceiptHandle']
            )

            logger.info(f"Job {job_id} completed successfully")

            # Clean up local files
            self.cleanup_job_dir(job_dir)

        except Exception as e:
            logger.error(f"Error processing job: {e}", exc_info=True)

            # Update status: failed
            try:
                job_id = json.loads(message['Body'])['job_id']
                self.update_status(
                    job_id,
                    'failed',
                    error_message=str(e),
                    completed_at=datetime.utcnow().isoformat()
                )
            except:
                pass

    def download_input(self, job: Dict, job_dir: Path) -> Path:
        """Download input data from S3"""
        s3_path = job['input_s3_path']
        logger.info(f"Downloading input from {s3_path}")

        # Parse S3 path (s3://bucket/key)
        if not s3_path.startswith('s3://'):
            raise ValueError(f"Invalid S3 path: {s3_path}")

        parts = s3_path[5:].split('/', 1)
        bucket = parts[0]
        key = parts[1] if len(parts) > 1 else ''

        # Download file
        local_path = job_dir / Path(key).name
        self.s3.download_file(bucket, key, str(local_path))

        logger.info(f"Downloaded to {local_path} ({local_path.stat().st_size} bytes)")
        return local_path

    def execute_inference(self, job: Dict, input_path: Path, job_dir: Path) -> Path:
        """Execute model-specific inference script"""
        model_name = job['model_name']
        model_version = job.get('model_version', 'latest')

        logger.info(f"Executing model: {model_name} (version: {model_version})")

        # Find model script
        script_path = Path(config.MODEL_SCRIPTS_DIR) / model_name / 'run.sh'

        if not script_path.exists():
            raise FileNotFoundError(f"Model script not found: {script_path}")

        # Output directory
        output_dir = job_dir / 'output'
        output_dir.mkdir(exist_ok=True)

        # Execute script
        # Script should accept: <input_path> <output_dir>
        cmd = [
            str(script_path),
            str(input_path),
            str(output_dir)
        ]

        logger.info(f"Running command: {' '.join(cmd)}")

        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=3600  # 1 hour timeout
        )

        if result.returncode != 0:
            logger.error(f"Model script failed: {result.stderr}")
            raise RuntimeError(f"Model execution failed: {result.stderr}")

        logger.info(f"Model output: {result.stdout}")

        return output_dir

    def upload_results(self, job: Dict, output_path: Path) -> str:
        """Upload results to S3"""
        job_id = job['job_id']
        output_s3_prefix = job.get('output_s3_path', f's3://{config.S3_OUTPUT_BUCKET}/{job_id}/')

        logger.info(f"Uploading results to {output_s3_prefix}")

        # Parse S3 path
        parts = output_s3_prefix[5:].split('/', 1)
        bucket = parts[0]
        prefix = parts[1] if len(parts) > 1 else ''

        # Upload all files in output directory
        uploaded_files = []
        for file_path in output_path.rglob('*'):
            if file_path.is_file():
                relative_path = file_path.relative_to(output_path)
                s3_key = f"{prefix}{relative_path}"

                self.s3.upload_file(
                    str(file_path),
                    bucket,
                    s3_key
                )

                uploaded_files.append(f"s3://{bucket}/{s3_key}")
                logger.info(f"Uploaded: {relative_path}")

        return output_s3_prefix

    def update_status(self, job_id: str, status: str, **kwargs):
        """Update job status in DynamoDB"""
        item = {
            'job_id': job_id,
            'status': status,
            'updated_at': datetime.utcnow().isoformat()
        }
        item.update(kwargs)

        self.status_table.put_item(Item=item)
        logger.info(f"Status updated: {job_id} -> {status}")

    def cleanup_job_dir(self, job_dir: Path):
        """Clean up job directory after processing"""
        try:
            import shutil
            shutil.rmtree(job_dir)
            logger.info(f"Cleaned up {job_dir}")
        except Exception as e:
            logger.warning(f"Failed to clean up {job_dir}: {e}")


def main():
    """Main entry point"""
    logger.info("Starting Inference Worker")

    # Validate configuration
    if not config.SQS_QUEUE_URL:
        raise ValueError("SQS_QUEUE_URL environment variable is required")

    # Start worker
    worker = InferenceWorker()
    worker.poll_queue()


if __name__ == '__main__':
    main()
```

### 3. Example Model Script (`models/segmentation/run.sh`)

```bash
#!/bin/bash
set -e

INPUT_FILE=$1
OUTPUT_DIR=$2

echo "Starting segmentation inference..."
echo "Input: $INPUT_FILE"
echo "Output: $OUTPUT_DIR"

# Check GPU available
if command -v nvidia-smi &> /dev/null; then
    echo "GPU Status:"
    nvidia-smi
else
    echo "WARNING: No GPU detected"
fi

# Run Python inference script
python3 /app/models/segmentation/model.py \
    --input "$INPUT_FILE" \
    --output "$OUTPUT_DIR" \
    --model-path /models/segmentation-v1.pth

echo "Segmentation complete!"
```

### 4. Example Model Implementation (`models/segmentation/model.py`)

```python
#!/usr/bin/env python3

import argparse
import torch
import numpy as np
from pathlib import Path
from PIL import Image

def load_model(model_path):
    """Load trained model"""
    # Example: Load your trained model
    model = torch.hub.load('pytorch/vision:v0.10.0', 'deeplabv3_resnet50', pretrained=False)
    model.load_state_dict(torch.load(model_path))

    device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')
    model.to(device)
    model.eval()

    return model, device

def process_tiff(input_path, model, device):
    """Process TIFF image"""
    # Load TIFF
    img = Image.open(input_path)
    img_array = np.array(img)

    # Preprocess
    # (Your specific preprocessing here)
    img_tensor = torch.from_numpy(img_array).float().unsqueeze(0).to(device)

    # Inference
    with torch.no_grad():
        output = model(img_tensor)

    # Post-process
    result = output.cpu().numpy()

    return result

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', required=True, help='Input TIFF path')
    parser.add_argument('--output', required=True, help='Output directory')
    parser.add_argument('--model-path', required=True, help='Model checkpoint path')
    args = parser.parse_args()

    print(f"Loading model from {args.model_path}")
    model, device = load_model(args.model_path)

    print(f"Processing {args.input}")
    result = process_tiff(args.input, model, device)

    # Save results
    output_dir = Path(args.output)
    output_dir.mkdir(parents=True, exist_ok=True)

    output_path = output_dir / 'segmentation_result.npy'
    np.save(output_path, result)

    print(f"Results saved to {output_path}")

if __name__ == '__main__':
    main()
```

### 5. Requirements (`requirements.txt`)

```
boto3==1.34.0
torch==2.1.0
torchvision==0.16.0
numpy==1.24.0
Pillow==10.0.0
```

### 6. Dockerfile

```dockerfile
FROM nvidia/cuda:12.0-runtime-ubuntu22.04

# Install Python
RUN apt-get update && apt-get install -y \
    python3.10 \
    python3-pip \
    && rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /app

# Copy requirements
COPY requirements.txt .
RUN pip3 install --no-cache-dir -r requirements.txt

# Copy application
COPY worker.py config.py ./
COPY models/ ./models/

# Make scripts executable
RUN find /app/models -name "*.sh" -exec chmod +x {} \;

# Run worker
CMD ["python3", "worker.py"]
```

---

## Kubernetes Deployment

### 1. Create Namespace (`kubernetes/namespace.yaml`)

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: inference-worker
  labels:
    name: inference-worker
```

### 2. Create Secret for AWS Credentials (`kubernetes/secret.yaml`)

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: aws-credentials
  namespace: inference-worker
type: Opaque
stringData:
  AWS_ACCESS_KEY_ID: "AKIAXXXXXXXXXXXXXXXX"
  AWS_SECRET_ACCESS_KEY: "your-secret-key-here"
  AWS_REGION: "eu-central-1"
  SQS_QUEUE_URL: "https://sqs.eu-central-1.amazonaws.com/123456789/ml-inference-jobs"
```

**Create secret via kubectl (more secure):**
```bash
kubectl create secret generic aws-credentials \
  --namespace=inference-worker \
  --from-literal=AWS_ACCESS_KEY_ID='AKIAXXXXXXXXXXXXXXXX' \
  --from-literal=AWS_SECRET_ACCESS_KEY='your-secret-key' \
  --from-literal=AWS_REGION='eu-central-1' \
  --from-literal=SQS_QUEUE_URL='https://sqs.eu-central-1.amazonaws.com/...'
```

### 3. Create Deployment (`kubernetes/deployment.yaml`)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inference-worker
  namespace: inference-worker
spec:
  replicas: 1  # Single worker (GPU shared)
  selector:
    matchLabels:
      app: inference-worker
  template:
    metadata:
      labels:
        app: inference-worker
    spec:
      containers:
      - name: worker
        image: your-registry/inference-worker:latest
        imagePullPolicy: Always
        resources:
          limits:
            nvidia.com/gpu: "1"  # Request GPU
            memory: 32Gi
            cpu: "16"
          requests:
            memory: 8Gi
            cpu: "4"
        env:
        - name: AWS_ACCESS_KEY_ID
          valueFrom:
            secretKeyRef:
              name: aws-credentials
              key: AWS_ACCESS_KEY_ID
        - name: AWS_SECRET_ACCESS_KEY
          valueFrom:
            secretKeyRef:
              name: aws-credentials
              key: AWS_SECRET_ACCESS_KEY
        - name: AWS_REGION
          valueFrom:
            secretKeyRef:
              name: aws-credentials
              key: AWS_REGION
        - name: SQS_QUEUE_URL
          valueFrom:
            secretKeyRef:
              name: aws-credentials
              key: SQS_QUEUE_URL
        - name: S3_INPUT_BUCKET
          value: "ml-inference-inputs"
        - name: S3_OUTPUT_BUCKET
          value: "ml-inference-outputs"
        - name: DYNAMODB_TABLE
          value: "ml_job_status"
        - name: POLL_INTERVAL_SECONDS
          value: "10"
        - name: LOG_LEVEL
          value: "INFO"
        volumeMounts:
        - name: models
          mountPath: /models
          readOnly: true
        - name: work-dir
          mountPath: /tmp/inference-jobs
      volumes:
      - name: models
        hostPath:
          path: /data/shared-models
          type: Directory
      - name: work-dir
        emptyDir:
          sizeLimit: 100Gi
      restartPolicy: Always
```

---

## Deployment Steps

### Step 1: Build Docker Image

```bash
cd inference-worker

# Build image
docker build -t inference-worker:latest .

# Test locally (without GPU)
docker run --rm \
  -e AWS_ACCESS_KEY_ID=xxx \
  -e AWS_SECRET_ACCESS_KEY=xxx \
  -e SQS_QUEUE_URL=https://... \
  -e AWS_REGION=eu-central-1 \
  inference-worker:latest

# Test with GPU
docker run --rm --gpus all \
  -e AWS_ACCESS_KEY_ID=xxx \
  -e AWS_SECRET_ACCESS_KEY=xxx \
  -e SQS_QUEUE_URL=https://... \
  -e AWS_REGION=eu-central-1 \
  inference-worker:latest
```

### Step 2: Deploy to Kubernetes

```bash
# Create namespace
kubectl apply -f kubernetes/namespace.yaml

# Create secret
kubectl apply -f kubernetes/secret.yaml

# Deploy worker
kubectl apply -f kubernetes/deployment.yaml

# Check status
kubectl get pods -n inference-worker
kubectl logs -f -n inference-worker deployment/inference-worker

# Verify GPU allocated
kubectl describe pod -n inference-worker <pod-name> | grep nvidia
```

### Step 3: Test End-to-End

**Send test job from AWS:**
```python
import boto3
import json
import uuid

sqs = boto3.client('sqs', region_name='eu-central-1')
queue_url = 'https://sqs.eu-central-1.amazonaws.com/.../ml-inference-jobs'

job = {
    'job_id': str(uuid.uuid4()),
    'model_name': 'segmentation',
    'model_version': '1.0.0',
    'input_s3_path': 's3://ml-inference-inputs/test-image.tiff',
    'output_s3_path': 's3://ml-inference-outputs/test-output/',
    'created_at': '2025-10-06T10:00:00Z'
}

response = sqs.send_message(
    QueueUrl=queue_url,
    MessageBody=json.dumps(job)
)

print(f"Message sent: {response['MessageId']}")
```

**Monitor worker logs:**
```bash
kubectl logs -f -n inference-worker deployment/inference-worker
```

**Check DynamoDB for status:**
```bash
aws dynamodb get-item \
  --table-name ml_job_status \
  --key '{"job_id": {"S": "your-job-id"}}'
```

---

## Scaling Considerations

### Multiple Workers (If Needed)

If you want multiple jobs processed in parallel:

```yaml
spec:
  replicas: 2  # Two workers
```

**GPU Sharing Logic:**
- Worker 1 gets GPU for first job
- Worker 2 waits (pod pending)
- When Worker 1 finishes → Worker 2 gets GPU
- Kubernetes handles scheduling automatically

### Priority Jobs

```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 1000

---
# In deployment.yaml, add:
spec:
  template:
    spec:
      priorityClassName: high-priority
```

---

## Monitoring & Alerting

### CloudWatch Metrics (from Worker)

Add to `worker.py`:
```python
import boto3

cloudwatch = boto3.client('cloudwatch')

def send_metric(metric_name, value, unit='Count'):
    cloudwatch.put_metric_data(
        Namespace='InferenceWorker',
        MetricData=[{
            'MetricName': metric_name,
            'Value': value,
            'Unit': unit
        }]
    )

# In process_message():
send_metric('JobsProcessed', 1)
send_metric('ProcessingTime', duration, 'Seconds')
```

### Prometheus Metrics

Add prometheus-client:
```python
from prometheus_client import Counter, Histogram, start_http_server

jobs_processed = Counter('jobs_processed_total', 'Total jobs processed')
job_duration = Histogram('job_duration_seconds', 'Job processing duration')

# Start metrics server
start_http_server(8000)

# In process_message():
with job_duration.time():
    # process job
    pass
jobs_processed.inc()
```

---

## Cost Estimate (AWS)

| Service | Usage | Cost/Month |
|---------|-------|------------|
| SQS | 1M requests | $0.40 |
| DynamoDB | 1M writes, 1M reads | $1.25 |
| S3 Storage | 100GB | $2.30 |
| S3 Data Transfer OUT | 500GB to Germany | $45 |
| **Total** | | **~$50/month** |

(Scales with usage - pay per request)

---

## Next Steps

1. ✅ AWS infrastructure set up
2. ✅ Worker application built
3. ✅ Deployed to Kubernetes
4. ✅ Integrated with backend

**Production Checklist:**
- [ ] Add error handling for network failures
- [ ] Implement retry logic
- [ ] Add dead-letter queue (DLQ) for failed jobs
- [ ] Set up monitoring/alerting
- [ ] Add job timeout handling
- [ ] Implement graceful shutdown
- [ ] Add model version management
- [ ] Document model script interface