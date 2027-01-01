# Private test server

One small server on AWS where testers try the websites and the Android apps with test payments. **It is not for real customers.** Creating it costs money or free credits, so it needs the approval of the owner first. Nothing here runs by itself.

| File | What it does |
|---|---|
| `aws.yaml` | Everything on AWS: server, disk, daily copies, address, names, cost warning, access for GitHub |
| `build.sh` | Builds the server program, the three websites and the two apps |
| `.github/workflows/test-server.yml` | Builds the newest `main` and installs it, when somebody starts it by hand |
| `setup.sh`, `install.sh` | Run on the server: programs, database, certificate, new version |
| `marketplace-test` | Commands on the server for testers, keys and backups |

## Who gets in

1. Only WireGuard answers from outside. A phone without a key sees nothing, not even a login page. There is no SSH.
2. Only phone numbers on the list can log in. No SMS is sent: the codes appear on `https://start.<domain>/codes/`.

Every tester can read all codes on that page, so one tester could log in as another one. Invite only people you trust, and use test names and test papers only. Admins need a password and an authenticator app.

Payments are test payments (`PAYMENT_PROVIDER=sandbox`). The code has no real payment gateway, and a production server refuses this setting.

## Create it

1. Open an AWS account. Turn on two-step login for it.
2. In Route 53, create a hosted zone for the domain. If the domain was bought elsewhere, enter the four name servers of the zone there.
3. In the region Mumbai (`ap-south-1`), open CloudFormation, **Create stack**, and upload `aws.yaml`. Fill in the domain such as `test.example.lk`, the zone, the email, the phone numbers of the testers, and the repository. GitHub writes the repository with its numbers: `alvinistan@135941598/Rydo@1514769450`. These numbers are not secret.
4. In GitHub under **Settings, Secrets and variables, Actions, Variables**, add the outputs of the stack: `TEST_SERVER_ROLE`, `TEST_SERVER_BUCKET`, `TEST_SERVER_ID`, `TEST_SERVER_REGION`, `TEST_SERVER_DOMAIN`. None of them is a password.
5. In GitHub under **Actions**, start **Install on the test server**.
6. In AWS, open the server and choose **Connect, Session Manager**. Then:

```bash
sudo marketplace-test admin          # the first login of the admin
sudo marketplace-test add-key kani   # shows a picture to scan in the WireGuard app, once for each phone
```

After the first login as admin, run `sudo marketplace-test admin-done`.

## Later

- **New version:** start the GitHub workflow again. The data is saved first. If the new version does not start, the version before comes back.
- **Apps:** each build is signed with a new throwaway key, so remove the old app from the phone before you install the new one.
- **Testers:** `sudo marketplace-test` shows all commands, such as `add-phone` and `remove-key`.
- **Backups:** database and papers every night on the disk, 7 kept, and a copy of the whole disk every day, 7 kept. To go back to one, stop the server (`systemctl stop marketplace`), make a new empty database and use `infrastructure/scripts/restore.sh`.
- **Do not change the stack without need.** AWS can want to replace the server when Ubuntu has a new image. The protection against deletion then keeps the old one with its data.

## Delete it

In the EC2 console, turn off the termination protection of the server and empty the bucket. Then delete the stack, the copies of the disk (snapshots) and the hosted zone. After that nothing costs money any more, except the domain.

## What was tried

On 1 January 2027 on a development machine with stand-ins for AWS, the certificate, the firewall and the WireGuard connection: installing from nothing, all three websites, live updates, login with a code from the page, a number that is not on the list, the commands, an update with a backup, and a broken version that was taken back. `aws.yaml` was checked with `cfn-lint`. **Not tried yet:** AWS itself, the real certificate, WireGuard on a phone, the GitHub workflow with its app builds, and whether the free plan allows every service in `aws.yaml`.
