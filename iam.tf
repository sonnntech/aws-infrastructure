data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  count = local.create_instance ? 1 : 0

  name               = "${var.project}-ec2"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

data "aws_iam_policy_document" "ec2" {
  statement {
    sid     = "ReadSourceAndPolicy"
    actions = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = [
      "${aws_s3_bucket.data.arn}/raw/*",
      "${aws_s3_bucket.data.arn}/policy/*",
    ]
  }

  statement {
    sid     = "WriteOutputs"
    actions = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
    resources = [
      "${aws_s3_bucket.data.arn}/share/*",
      "${aws_s3_bucket.data.arn}/quarantine/*",
      "${aws_s3_bucket.data.arn}/logs/*",
      "${aws_s3_bucket.data.arn}/results/*",
    ]
  }

  statement {
    sid       = "ListOwnBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.data.arn]
  }

  statement {
    sid       = "ReadHmacKey"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [aws_ssm_parameter.hmac_key.arn]
  }

  statement {
    sid       = "DecryptSsmParameter"
    actions   = ["kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${var.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "ec2" {
  name   = "${var.project}-ec2-inline"
  role   = local.role_name
  policy = data.aws_iam_policy_document.ec2.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  count = local.create_instance ? 1 : 0

  role       = aws_iam_role.ec2[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2" {
  count = local.create_instance ? 1 : 0

  name = "${var.project}-ec2"
  role = aws_iam_role.ec2[0].name
}
