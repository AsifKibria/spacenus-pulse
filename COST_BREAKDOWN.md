# Complete Cost Breakdown - GPU Server Infrastructure

## Summary

**Total Monthly Cost: €0-50 + AWS usage (~$50)**

All infrastructure software is **FREE**. You only pay for:
1. Electricity (GPU server running)
2. AWS services (pay-per-use)

---

## Infrastructure Costs (Local Server)

### Software: **€0/month** ✅

| Component | License | Cost |
|-----------|---------|------|
| Ubuntu Server | Open Source | FREE |
| Docker | Open Source | FREE |
| Kubernetes (K3s) | Apache 2.0 | FREE |
| NVIDIA Container Toolkit | Open Source | FREE |
| NVIDIA GPU Operator | Open Source | FREE |
| Cloudflare Tunnel | Free Tier | FREE (unlimited) |
| JupyterHub | BSD License | FREE |
| Prometheus/Grafana | Apache/AGPL | FREE |

**Total Software: €0/month**

### Hardware/Electricity: €50-150/month

| Component | Power Draw | Cost (€0.30/kWh) |
|-----------|------------|------------------|
| GPU (NVIDIA) | 250-350W | €54-76/month @ 100% |
| CPU + RAM | 100-150W | €22-32/month |
| Storage (SSD/HDD) | 10-20W | €2-4/month |
| **Idle (no GPU load)** | **~150W** | **~€32/month** |
| **Under Load** | **~450W** | **~€97/month** |

**Realistic Cost:**
- **Light usage** (GPU 20% time): ~€50/month
- **Heavy usage** (GPU 80% time): ~€120/month
- **24/7 full load**: ~€150/month

---

## Cloud/Network Costs

### Cloudflare Tunnel: **FREE** ✅

| Feature | Free Tier | Your Usage | Cost |
|---------|-----------|------------|------|
| Tunnels | Unlimited | 1 | FREE |
| Bandwidth | Unlimited | Unlimited | FREE |
| Subdomains | Unlimited | 3-5 | FREE |
| Users | Unlimited | Team size | FREE |
| DDoS Protection | Included | Yes | FREE |
| Zero Trust Auth | 50 users | <50 | FREE |

**Total: €0/month**

No paid tier needed unless you want:
- Advanced WAF rules (not needed)
- Access for >50 users (you have <10)
- Custom compliance (not needed)

### Alternative: Tailscale VPN

| Plan | Users | Devices | Cost |
|------|-------|---------|------|
| Free | 3 | 100 | FREE |
| Personal Pro | Unlimited | 100 | $48/year |
| Team | Unlimited | Unlimited | $6/user/month |

**Recommendation:** Free tier is sufficient

---

## AWS Costs (Pay-per-Use)

### Baseline Cost: ~$50/month

Assumes:
- 10,000 jobs/month
- Average 500MB input/output per job
- 5TB total data transfer/month

| Service | Usage | Unit Cost | Monthly Cost |
|---------|-------|-----------|--------------|
| **SQS** | 100K requests | $0.40/M | $0.04 |
| **DynamoDB** | 100K writes, 200K reads | $1.25/M writes | $0.38 |
| **S3 Storage** | 500GB average | $0.023/GB | $11.50 |
| **S3 PUT/POST** | 100K requests | $0.005/1K | $0.50 |
| **S3 GET** | 200K requests | $0.0004/1K | $0.08 |
| **Data Transfer OUT** | 5TB to Germany | $0.09/GB | $450 |

**Wait, Data Transfer is expensive! 💸**

### Optimizing Data Transfer Costs

**Problem:** $0.09/GB for transfer to Germany = $450 for 5TB

**Solution 1: Use CloudFront** (AWS CDN)
- First 10TB/month: $0.085/GB
- Cache in Frankfurt edge location
- **Saves:** Minimal (~5%)

**Solution 2: AWS Direct Connect** (Not worth it)
- Requires physical fiber connection
- $0.02/GB transfer
- $0.30/hour port fee (~$216/month)
- **Only worth if:** >20TB/month

**Solution 3: Reduce Transfer Size** ⭐ **RECOMMENDED**
- Compress results before upload
- Only transfer final outputs (not intermediate files)
- Use efficient formats (WebP instead of PNG, etc.)
- **Reduction:** 5TB → 1TB = $90 instead of $450

**Solution 4: Keep More Data in AWS**
- Process and store results in AWS
- Only download when needed
- Backend reads from S3 (no transfer cost)
- **Savings:** 80-90%

### Optimized AWS Costs: ~$15-30/month

With optimizations:

| Service | Optimized Usage | Monthly Cost |
|---------|-----------------|--------------|
| SQS | 100K requests | $0.04 |
| DynamoDB | 100K operations | $0.50 |
| S3 Storage | 500GB | $11.50 |
| S3 Requests | 300K | $0.60 |
| Data Transfer OUT | 500GB (compressed) | $45 |
| **Total** | | **~$58/month** |

**Further optimization (backend reads from S3):**

| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| SQS | 100K requests | $0.04 |
| DynamoDB | 100K operations | $0.50 |
| S3 Storage | 1TB (accumulating) | $23 |
| S3 Requests | 300K | $0.60 |
| Data Transfer | 50GB (only errors/logs) | $4.50 |
| **Total** | | **~$28/month** |

---

## Cost Comparison: Cloud vs Local

### Option A: Your Setup (Local GPU + AWS)

| Component | Cost/Month |
|-----------|------------|
| Electricity (GPU server) | €80 |
| AWS (optimized) | $28 (€26) |
| **Total** | **€106/month** |

**One-time:** GPU server hardware (already have)

### Option B: AWS EC2 with GPU

| Instance Type | Specs | Cost/Month |
|---------------|-------|------------|
| g5.xlarge | 1x A10G, 24GB VRAM | $1.006/hr = $730/month |
| g5.2xlarge | 1x A10G, 48GB RAM | $1.212/hr = $878/month |
| g4dn.xlarge | 1x T4, 16GB VRAM | $0.526/hr = $381/month |

**Plus:** Storage ($100-200), data transfer ($50)

**Total: $431-1000/month** 😱

### Option C: AWS Lambda + S3 (Serverless)

Not viable for GPU inference (Lambda has no GPU support)

### Verdict: Local GPU is 4-10x cheaper ✅

---

## Total Cost Summary

### Phase 1: Server Setup

| Item | Cost |
|------|------|
| Software (K8s, Docker, etc.) | FREE |
| Cloudflare Tunnel | FREE |
| Electricity (idle server) | €32/month |
| **Phase 1 Total** | **€32/month** |

### Phase 2: Worker Application + AWS

| Item | Cost |
|------|------|
| Worker software | FREE |
| AWS services (optimized) | €26/month ($28) |
| GPU usage (20% load) | €20/month |
| **Phase 2 Total** | **€78/month** |

### Full Production

| Scenario | Monthly Cost | Annual Cost |
|----------|--------------|-------------|
| **Low usage** (5K jobs/month) | €55 | €660 |
| **Medium usage** (10K jobs/month) | €106 | €1,272 |
| **Heavy usage** (50K jobs/month) | €180 | €2,160 |

**Compare to AWS GPU:**
- Low usage: €380/month ($431 on AWS EC2) → **Save €325/month**
- Medium usage: €730/month → **Save €624/month**
- Heavy usage: €878/month → **Save €698/month**

**ROI:** If your GPU server cost €3000, break-even in 5-10 months vs AWS

---

## Cost Optimization Tips

### 1. Compress Everything
```python
# Before S3 upload
import gzip
with gzip.open('output.tar.gz', 'wb') as f:
    # compress results
```
**Savings:** 60-80% on transfer costs

### 2. Lifecycle Policies (S3)
```bash
# Delete old data after 90 days
aws s3api put-bucket-lifecycle-configuration \
  --bucket ml-inference-outputs \
  --lifecycle-configuration file://lifecycle.json
```
**Savings:** $10-50/month on storage

### 3. S3 Intelligent-Tiering
- Auto-moves infrequent data to cheaper storage
- $0.023 → $0.0125/GB
**Savings:** 45% on old data

### 4. Reserved Capacity (DynamoDB)
If you have consistent load:
- On-demand: $1.25/M writes
- Reserved: $0.76/M writes (1-year)
**Savings:** 40% on DynamoDB

### 5. GPU Time Sharing
- Schedule low-priority jobs during night
- Colleagues use GPU during day
- Worker uses GPU during night
**Savings:** €0 (you already have it)

### 6. Batch Processing
- Wait for 10 jobs before starting
- Process all together
- Upload once
**Savings:** 50% on API calls

---

## Scaling Projections

### What if you 10x your workload?

| Jobs/Month | AWS Cost | Electricity | Total | AWS GPU Cost |
|------------|----------|-------------|-------|--------------|
| 10K | €26 | €80 | **€106** | €730 |
| 50K | €80 | €120 | **€200** | €730 |
| 100K | €150 | €150 | **€300** | €730 |
| 500K | €500 | €150 | **€650** | €1,460 (2x GPU) |

**Key insight:** Local GPU stays flat, only AWS costs scale

---

## Hidden Costs to Consider

### Time Costs
- **Setup time:** 8-16 hours (one-time)
- **Maintenance:** ~2 hours/month
- **Monitoring:** ~1 hour/month

**Value your time at €50/hr:**
- Setup: €400-800 (one-time)
- Monthly: €150

**Still cheaper than AWS after month 1** ✅

### Internet Bandwidth
- 1Gbps = plenty for 500GB upload/day
- **No bandwidth limit fees** in Germany (residential)
- **Cost:** Included in internet plan

### Storage Expansion
- 7TB should last 6-12 months
- Additional 2TB SSD: €150 (one-time)

---

## Final Recommendation

### Start with Minimal Setup

**Month 1-2: Testing**
- Free Cloudflare Tunnel
- Free K3s + Docker
- AWS Free Tier (SQS, DynamoDB mostly free)
- **Cost: ~€40/month** (just electricity)

**Month 3+: Production**
- Optimize data transfer
- Add monitoring
- Scale as needed
- **Cost: €80-120/month**

**Total Year 1:**
- Setup: €0 software, €80 electricity during setup
- Running: €106/month average
- **Annual: ~€1,350**

**Compare to AWS GPU:** €8,760/year

**You save: €7,410/year** 🎉

---

## Cost Breakdown by Category

```
Local Infrastructure (Monthly)
├── Electricity
│   ├── Base (CPU, RAM, Storage): €32
│   ├── GPU (20% utilization): €20
│   └── Network equipment: €3
│   Total: €55
│
├── Cloud Services (AWS)
│   ├── Compute (Lambda, SQS): €1
│   ├── Storage (S3): €12
│   ├── Database (DynamoDB): €1
│   ├── Data Transfer: €45 → €5 (optimized)
│   └── Other: €1
│   Total: €20 (€60 unoptimized)
│
├── Software & Licenses
│   ├── Operating System: €0
│   ├── Orchestration: €0
│   ├── Monitoring: €0
│   ├── VPN/Tunnel: €0
│   └── Development Tools: €0
│   Total: €0
│
└── TOTAL: €75-106/month
    (€55 local + €20 AWS)
```

---

## Questions?

**Q: What if I need more GPU power?**
A: Add second GPU to same server. Cost: +€50/month electricity, no AWS change

**Q: What if colleagues need GPUs 24/7?**
A: Still cheaper. 2x local GPU (€100) vs 2x AWS EC2 (€1,460)

**Q: Hidden AWS costs?**
A: Watch data transfer. Use compression. Keep data in S3.

**Q: Can I reduce electricity cost?**
A: Yes, set server to sleep when not used (save 70%), wake-on-LAN when needed

**Q: Is Cloudflare Tunnel really free forever?**
A: Yes, for your use case. They make money on enterprise features you don't need.