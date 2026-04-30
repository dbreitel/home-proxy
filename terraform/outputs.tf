output "instance_id" {
  description = "EC2 instance ID — copy this to .env as INSTANCE_ID"
  value       = aws_instance.proxy.id
}

output "public_ip" {
  description = "Public IP at deploy time (changes on each start/stop — use start.sh to get current IP)"
  value       = aws_instance.proxy.public_ip
}
