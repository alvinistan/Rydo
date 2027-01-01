# Private test server

One small server on AWS where testers try the websites and the Android apps with test payments. **It is not for real customers.** **Only free AWS credits may pay for it**, so it is created only on the free plan of AWS, where AWS cannot charge the card. Creating it needs the approval of the owner first. Nothing here runs by itself.

| File | What it does |
|---|---|
| `aws.yaml` | Everything on AWS: server, disk, daily copies, address, names, warnings by email, access for GitHub |
| `aws.sh` | Checks the AWS account, shows the cost, creates the server and makes the keys for the phones. Runs in AWS CloudShell |
| `build.sh` | Builds the server program, the three websites and the two apps |
| `.github/workflows/test-server.yml` | Builds the newest `main` and installs it, when somebody starts it by hand |
| `setup.sh`, `install.sh` | Run on the server: programs, database, certificate, new version |
| `marketplace-test` | Commands on the server for testers, keys, health and backups |

## Who gets in

1. Only WireGuard answers from outside. A phone without a key sees nothing, not even a login page. SSH works only inside that connection, only with a key, and never as root. The database and Redis listen only on the server itself.
2. Only phone numbers on the list can log in. No SMS is sent: the codes appear on `https://start.<domain>/codes/`.

Every tester can read all codes on that page, so one tester could log in as another one. Invite only people you trust, and use test names and test papers only. Admins need a password and an authenticator app.

Payments are test payments (`PAYMENT_PROVIDER=sandbox`). The code has no real payment gateway, and a production server refuses this setting.

## Create it

Everything runs in the browser, also on a phone. **Nobody gets a password or an access key of AWS:** the owner of the account runs the script in AWS CloudShell with their own login.

1. Turn on two-step login for the AWS account.
2. In the AWS console choose the region Mumbai (`ap-south-1`) and open **CloudShell**. Then get the files and check the account. This creates nothing:

   ```bash
   git clone --depth 1 https://github.com/alvinistan/Rydo.git
   bash Rydo/infrastructure/test-server/aws.sh check example.lk
   ```

   It shows the plan, the credits left, how many credits the server uses a month and how long they last. It says STOP when the account is not on the free plan or the credits are not enough.
3. After the owner has approved it: `bash Rydo/infrastructure/test-server/aws.sh create`. It refuses for the same reasons. It asks for a name such as `test.example.lk`, an email and the phone numbers, and creates the server only after a typed `yes`.
4. Where the DNS of the domain is, add the four NS records that it shows. Only the test name moves. The domain itself and its website and email stay as they are. Do this before step 6, because the certificate needs it.
5. In GitHub under **Settings, Secrets and variables, Actions, Variables**, add the variable `TEST_SERVER` with the value that it shows. It is not a password.
6. In GitHub under **Actions**, start **Install on the test server**.
7. In CloudShell:

   ```bash
   bash Rydo/infrastructure/test-server/aws.sh run admin   # the first login of the admin
   bash Rydo/infrastructure/test-server/aws.sh key kani    # a file for the WireGuard app, one for each phone
   ```

8. AWS asks by email whether warnings are wanted. Open the link in it.

After the first login as admin, run `aws.sh run admin-done`.

## Later

- **New version:** start the GitHub workflow again. The data is saved first. If the new version does not start, the version before comes back.
- **Apps:** each build is signed with a new throwaway key, so remove the old app from the phone before you install the new one.
- **Testers:** `sudo marketplace-test` shows all commands, such as `add-phone` and `remove-key`.
- **On the server:** `aws.sh server` opens it. For SSH, `sudo marketplace-test add-ssh-key "ssh-ed25519 ..."`, switch WireGuard on, then `ssh ubuntu@10.8.0.1`. Java 21, Node.js 22, Git and Nginx are installed.
- **Health:** every 5 minutes the server looks at the program, the services, disk, memory and backups. `sudo marketplace-test watch` shows the result. AWS sends an email when something stays wrong for 15 minutes, when the server does not answer, when it is busy for half an hour, and when a month gets more expensive than expected.
- **Backups:** database and papers every night on the disk, 7 kept, and a copy of the whole disk every day, 7 kept. To go back to one, stop the server (`systemctl stop marketplace`), make a new empty database and use `infrastructure/scripts/restore.sh`.
- **Do not change the stack without need.** AWS can want to replace the server when Ubuntu has a new image. The protection against deletion then keeps the old one with its data.

## When the credits end

The free plan ends after 6 months or when the credits are used up. AWS then closes the account, charges nothing, and keeps the data for 90 days. Save a backup before that day. **Never choose "Upgrade plan":** after that AWS can charge the card.

## Delete it

Turn off the termination protection of the server (EC2) and of the stack (CloudFormation). Delete the copies in the vault `marketplace-test` (AWS Backup) and empty the bucket. Then delete the stack, and remove the four NS records. After that nothing costs money any more.

## What was tried

On 1 January 2027 on a development machine with stand-ins for AWS, the certificate, the firewall and the WireGuard connection: installing from nothing, all three websites, live updates, login with a code from the page, a number that is not on the list, the commands, an update with a backup, and a broken version that was taken back. `aws.yaml` was checked with `cfn-lint`, and every command of `aws.sh` with a stand-in for AWS. **Not tried yet:** AWS itself, the real certificate, WireGuard on a phone, the GitHub workflow with its app builds, Node.js and the SSH settings on a real Ubuntu server, and whether the free plan allows every service in `aws.yaml`.
