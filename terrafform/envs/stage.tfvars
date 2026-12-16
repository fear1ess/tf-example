# Public demonstration inputs, not secrets or a deployed environment.
# Replace the image placeholder before any deployment.
environment                = "stage"
project_name               = "tf-example"
aws_region                 = "us-east-2"
availability_zones         = ["us-east-2a", "us-east-2b"]
endpoint_availability_zone = "us-east-2a"
vpc_cidr                   = "10.43.0.0/16"
container_image            = "REPLACE_WITH_REVIEWED_IMAGE_DIGEST"
container_port             = 8080
desired_count              = 0
