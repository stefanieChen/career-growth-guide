#!/bin/bash
git status
git branch -M main
git add .
git commit -m "Initial commit: Add learning guides for AI, testing, and SSD/UFS"
git remote add origin https://github.com/stefanieChen/career-growth-guide
git push -u origin main
