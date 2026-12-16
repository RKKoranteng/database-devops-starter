# Roadmap

Planned work for this repo, roughly in priority order. When something is done, I'll remove it off here and add a line for it to [CHANGELOG.md](CHANGELOG.md).

## Finish what's started

- Run the whole pipeline end to end for dev and confirm it passes: provision, then lint, the throwaway database test and the deploy
- Set up the test and prod servers: their folders in `infra/servers/` are still empty, only dev exists
- Add a quick start to the README with the high-level steps to get the pipeline running

## Security

- Replace the default Vagrant SSH key with a key made for this project
- Give the application its own login with fewer rights, separate from the owner account that deploys schema changes
- Turn on encrypted (SSL) connections to Postgres
- Turn the second lint layer (Squawk) back on in Jenkins, with its rule settings back in the repo

## Safer deploys

- Use the lint risk level: ask for extra approval when a change is marked high risk
- Promote changes in order (dev, then test, then prod) instead of deploying each environment on its own
- Take a backup or restore point before each prod deploy
- Add a rollback job to undo the last deploy if something goes wrong

## Automation

- Start the schema job automatically when changes are pushed to Git, not only by hand or after provisioning
- Track DORA metrics: how often you deploy, how long a change takes to ship, how often deploys fail and how fast you recover

## Portability

- Move the network adapter name out of the code, since it only matches one machine's network card
- Store Terraform state somewhere safer than the local folder
- Document the Windows-specific setup: VirtualBox, Smart App Control, and Jenkins running as your own user
