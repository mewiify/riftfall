# Riftfall feedback board data

This branch holds the feedback board's posts, votes, comments and fixes. It never merges into `main`.
Don't edit it by hand: use `lune run tools/feedback` from a checkout of `main` (guide: `tools/feedback/README.md`).

- `posts/<id>.json`: one post (type broken / notfun / needswork / works, area, title, body, evidence).
- `votes/<post-id>/<session>.json`: one vote per session per post.
- `comments/<post-id>/`: extra evidence on a post.
- `fixed/<post-id>.json`: the merged PR that fixed it.
