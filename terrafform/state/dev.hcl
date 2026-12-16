# Partial configuration for the local backend declared in versions.tf.
# Path is relative to the Terraform working directory (terrafform/).
# Actual state remains Git-ignored; this file contains configuration only.
# In future can be reconfigured to s3:bucket/dev.tfstate
path = "state/dev.tfstate"
