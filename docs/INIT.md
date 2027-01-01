# New repo from scratch

```sh
   mkdir KeeNote && cd KeeNote
   jj git init                      # creates .jj + .git (colocated is default)

   # write your files...
   jj commit -m "Initial commit"    # commits working copy, opens a fresh empty @
   jj bookmark create main -r @-   # point main at that commit
   jj git remote add origin <url>   # e.g. user.tngl.sh@tangled.org:did:plc:esdfsfsdfdsf12343
   jj git push --remote origin --bookmark main
```

For GitHub, the URL is `https://github.com/<owner>/<repo>.git`; for Tangled use the SSH-style URL.

## Everyday loop after that

```sh
   jj commit -m "msg"
   jj bookmark set main -r @-       # bookmarks don't move on their own
   jj git push --remote origin --bookmark main
```
