#!/usr/bin/env bash
# Checks an AWS account and creates the private test server. Runs in AWS CloudShell, with the login of the account owner.
# So nobody else gets a password or a key of AWS.
#   bash aws.sh check             shows credits, allowed sizes and costs. Creates nothing and costs nothing
#   bash aws.sh create            shows the cost again, asks, and then creates the server
#   bash aws.sh values            shows the name servers and the value for GitHub again
#   bash aws.sh key kani          makes a file for the WireGuard app on one phone
#   bash aws.sh run <command>     runs "marketplace-test <command>" on the server, such as: run admin
#   bash aws.sh server            opens the server itself
set -euo pipefail

export AWS_REGION=ap-south-1 AWS_DEFAULT_REGION=ap-south-1 AWS_PAGER=""
stack=marketplace-test
here=$(cd "$(dirname "$0")" && pwd)

# USD a month in Mumbai for 730 hours, from the price list of AWS of December 2026: server, then disk 3.65, fixed address 3.65,
# daily copies 0.75 and name server 0.50.
cost() { case "$1" in t4g.small) echo 16.72 ;; t4g.medium) echo 24.90 ;; esac; }
memory() { case "$1" in t4g.small) echo "2 GB" ;; t4g.medium) echo "4 GB" ;; esac; }
calc() { awk "BEGIN {printf \"$1\", $2}"; }

plan=UNKNOWN credits="" ends="" sizes=()
look() {
  aws sts get-caller-identity > /dev/null || { echo "Open this in CloudShell, after logging in to AWS." >&2; exit 1; }
  local state
  # This service answers only in us-east-1. Accounts from before July 2025 have no such plan.
  if state=$(aws freetier get-account-plan-state --region us-east-1 --output text \
    --query '[accountPlanType, accountPlanStatus, accountPlanRemainingCredits.amount, accountPlanExpirationDate]' 2> /dev/null); then
    read -r plan _ credits ends <<< "$state"
  fi
  if [ "$credits" = None ]; then credits=""; fi
  if [ "$ends" = None ]; then ends=""; fi
  sizes=(t4g.small)
  if [ "$plan" != FREE ] || [ -n "$(aws ec2 describe-instance-types --instance-types t4g.medium --filters Name=free-tier-eligible,Values=true --query 'InstanceTypes[].InstanceType' --output text)" ]; then
    sizes+=(t4g.medium)
  fi
}

show() {
  echo
  case "$plan" in
    FREE) echo "Plan: free. AWS charges no money on this plan. It ends ${ends:+on ${ends%%T*}, or }when the credits are used up." ;;
    PAID) echo "Plan: paid. Credits are used first. After that AWS charges your card." ;;
    *) echo "Plan: not shown by AWS, so the account is probably older. Look under Billing, Credits." ;;
  esac
  echo "Credits left: ${credits:+USD }${credits:-not shown. Look under Billing, Credits}"
  echo
  echo "Allowed sizes, all with 2 processors, 40 GB disk, daily copies and a fixed address:"
  local size
  for size in "${sizes[@]}"; do
    printf '  %-10s %s memory: USD %s a month, USD %s with 18%% tax' "$size" "$(memory "$size")" "$(cost "$size")" "$(calc %.2f "$(cost "$size") * 1.18")"
    if [ -n "$credits" ]; then printf '. The credits last about %s months' "$(calc %.1f "$credits / $(cost "$size")")"; fi
    echo
  done
  [ "${#sizes[@]}" = 2 ] || echo "  4 GB (t4g.medium) is not allowed on the free plan."
}

check() {
  look
  show
  echo
  local ok=true free vpc
  vpc=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
  if [ "$vpc" = None ]; then echo "PROBLEM: this account has no standard network in Mumbai."; ok=false; fi
  free=$(aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A --query Quota.Value --output text 2> /dev/null || echo 0)
  if [ "${free%%.*}" -lt 2 ]; then echo "PROBLEM: AWS allows this account ${free%%.*} processors in Mumbai. The server needs 2."; ok=false; fi
  if aws cloudformation describe-stacks --stack-name "$stack" > /dev/null 2>&1; then echo "NOTE: the test server was already created."; fi
  echo "Servers that already run in Mumbai: $(aws ec2 describe-instances --filters Name=instance-state-name,Values=running --query 'length(Reservations[].Instances[])' --output text)"
  if [ -n "${1:-}" ]; then
    # Who runs the DNS of the domain, where the name servers of the test name are entered later.
    echo "DNS of $1: $(curl -sf -m 10 "https://dns.google/resolve?name=$1&type=NS" | python3 -c 'import json, sys; print(", ".join(a["data"] for a in json.load(sys.stdin).get("Answer", []) if a["type"] == 2) or "no name servers found")' 2> /dev/null || echo "could not be looked up")"
  fi
  echo
  if $ok; then echo "The account is ready. Nothing was created."; else echo "Not ready yet. Nothing was created."; fi
}

ask() { # the question, the pattern of a valid answer, what to say otherwise
  local answer
  while true; do
    read -rp "$1: " answer
    if [[ "$answer" =~ ^$2$ ]]; then REPLY=$answer; return; fi
    echo "  $3"
  done
}

create() {
  if aws cloudformation describe-stacks --stack-name "$stack" > /dev/null 2>&1; then
    echo "The test server was already created. \"bash aws.sh values\" shows its values. This script does not change it." >&2
    exit 1
  fi
  look
  show
  echo
  local size=t4g.small domain email phones numbers
  if [ "${#sizes[@]}" = 2 ]; then
    ask "Memory, 2 or 4 GB" "[24]" "Write 2 or 4"
    if [ "$REPLY" = 4 ]; then size=t4g.medium; fi
  fi
  ask "Name for the test server, such as test.example.lk" "[a-z0-9-]+(\.[a-z0-9-]+){2,}" "Put a word before your domain, such as test.example.lk"
  domain=$REPLY
  ask "Email for warnings, also the login of the first admin" "[^@[:space:]]+@[^@[:space:]]+" "This is not an email address"
  email=$REPLY
  ask "Phone numbers of the testers, with commas and no spaces" "\+947[0-9]{8}(,\+947[0-9]{8})*" "Write them like +94771234567,+94777654321"
  phones=$REPLY
  numbers=$(tr , '\n' <<< "$phones" | sort -u | wc -l)
  echo
  echo "This creates a server with $(memory "$size") memory for $numbers tester(s) at $domain."
  echo "It costs about USD $(cost "$size") a month, or USD $(calc %.2f "$(cost "$size") * 1.18") with 18% tax, until it is deleted. Credits are used first."
  read -rp "Write yes to create it: " REPLY
  if [ "$REPLY" != yes ]; then echo "Nothing was created."; exit 0; fi

  echo "This takes about 5 minutes. Keep this page open."
  # If a part fails, AWS removes the others again.
  if ! aws cloudformation deploy --stack-name "$stack" --template-file "$here/aws.yaml" --capabilities CAPABILITY_IAM --parameter-overrides \
    "Domain=$domain" "Email=$email" "TesterPhones=$phones" "InstanceType=$size" "GitHubRepository=${GITHUB_REPOSITORY_ID:?}"; then
    echo "It did not work. The reasons of AWS:" >&2
    # shellcheck disable=SC2016
    aws cloudformation describe-stack-events --stack-name "$stack" --output text \
      --query 'StackEvents[?contains(ResourceStatus, `FAILED`)].[LogicalResourceId, ResourceStatusReason]' | head -5 >&2
    echo "Then delete the rest with: aws cloudformation delete-stack --stack-name $stack" >&2
    exit 1
  fi
  aws ec2 modify-instance-attribute --instance-id "$(output Server)" --disable-api-termination
  aws cloudformation update-termination-protection --stack-name "$stack" --enable-termination-protection > /dev/null
  values
}

output() { aws cloudformation describe-stacks --stack-name "$stack" --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text; }

values() {
  local variable domain server
  variable=$(output GitHubVariable)
  domain=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1])["domain"])' "$variable")
  echo
  echo "1. Where the DNS of your domain is, add these 4 records. Type NS, name ${domain%%.*}:"
  for server in $(output NameServers); do echo "     $server"; done
  echo "   Do not change the name servers of the domain itself."
  echo
  echo "2. In GitHub, add the variable TEST_SERVER with this value:"
  echo "$variable"
}

# Through the connection of AWS, so that nothing that is shown is kept in its history.
run() {
  local words
  printf -v words '%q ' "$@"
  aws ssm start-session --target "$(output Server)" --document-name AWS-StartInteractiveCommand \
    --parameters "$(python3 -c 'import json, sys; print(json.dumps({"command": [sys.argv[1]]}))' "sudo marketplace-test $words")"
}

key() {
  [[ "${1:-}" =~ ^[a-z0-9-]{1,10}$ ]] || { echo "Use a name of at most 10 small letters, such as kani" >&2; exit 1; }
  local file="$HOME/test-$1.conf" work private public id answer state domain
  if [ -e "$file" ]; then echo "$file is already there" >&2; exit 1; fi
  work=$(mktemp -d)
  # The private half stays here and in the file. The server gets only the public half.
  (umask 077; openssl genpkey -algorithm X25519 -outform DER -out "$work/key")
  private=$(tail -c 32 "$work/key" | base64)
  public=$(openssl pkey -inform DER -in "$work/key" -pubout -outform DER | tail -c 32 | base64)
  rm -rf "$work"
  id=$(aws ssm send-command --instance-ids "$(output Server)" --document-name AWS-RunShellScript \
    --parameters "commands=[\"/usr/local/sbin/marketplace-test allow-key $1 $public\"]" --query Command.CommandId --output text)
  state=Pending
  for _ in $(seq 30); do
    sleep 2
    state=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$(output Server)" --query Status --output text 2> /dev/null || echo Pending)
    case "$state" in Pending | InProgress | Delayed) ;; *) break ;; esac
  done
  if [ "$state" != Success ]; then
    aws ssm get-command-invocation --command-id "$id" --instance-id "$(output Server)" --query StandardErrorContent --output text >&2
    exit 1
  fi
  answer=$(aws ssm get-command-invocation --command-id "$id" --instance-id "$(output Server)" --query StandardOutputContent --output text)
  [[ "$answer" =~ ADDRESS=([0-9.]+)\ SERVER_KEY=([A-Za-z0-9+/=]+) ]] || { echo "The server gave no address: $answer" >&2; exit 1; }
  domain=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1])["domain"])' "$(output GitHubVariable)")
  # Only the test server goes through this connection. Everything else on the phone stays as it is.
  (umask 077; printf '[Interface]\nPrivateKey = %s\nAddress = %s/32\n\n[Peer]\nPublicKey = %s\nEndpoint = door.%s:51820\nAllowedIPs = 10.8.0.1/32\n' \
    "$private" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "$domain" > "$file")
  echo "Made $file"
  echo "In CloudShell choose Actions, Download file, and write this name. Open the file in the WireGuard app, switch it on,"
  echo "then open https://start.$domain. Give each file to one phone only, and then delete it here: rm $file"
}

# The repository whose main branch may install new versions, with the numbers that GitHub writes for AWS. Not secret.
GITHUB_REPOSITORY_ID=${GITHUB_REPOSITORY_ID:-alvinistan@135941598/Rydo@1514769450}

case "${1:-}" in
  check) check "${2:-}" ;;
  create) create ;;
  values) values ;;
  key) key "${2:-}" ;;
  run) shift; run "$@" ;;
  server) aws ssm start-session --target "$(output Server)" ;;
  *) sed -n '2,/^set/{/^set/d;s/^# \{0,1\}//;p}' "$0"; exit 1 ;;
esac
