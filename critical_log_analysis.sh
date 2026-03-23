#!/bin/bash

###############################################################################################
# Script: critical_log_analysis.sh
# Purpose: Filter critical log entries, tokenize them,
#          count word frequency and save the top 10 results.
# Note: This script was made using Copilot based on the instructions given in the checkpoint.
##############################################################################################

# ---------------------------------------------------------
# Step 1 — Filter critical log lines
# ---------------------------------------------------------

# Use grep to extract only lines containing ERROR, CRITICAL, or FATAL.
# -i makes the search case-insensitive (matches error, Error, ERROR, etc.)
# -E enables extended regex so we can use the | operator for OR matching.
# The results are stored in a variable so we don't re-read the file later.
filtered_lines=$(grep -iE "ERROR|CRITICAL|FATAL" sys_log.txt)

# ---------------------------------------------------------
# Step 2 — Tokenize the filtered lines
# ---------------------------------------------------------

# Convert the filtered text into individual tokens (one word per line).
# 1. echo "$filtered_lines" outputs the filtered text.
# 2. tr '[:space:]' '\n' converts all whitespace into newlines.
#    This ensures each word appears on its own line.
# 3. sed 's/[^a-zA-Z0-9]//g' removes punctuation and symbols.
#    This makes "error:" and "error" identical.
# 4. grep -v '^$' removes empty lines created by stripping punctuation.
tokens=$(echo "$filtered_lines" \
    | tr '[:space:]' '\n' \
    | sed 's/[^a-zA-Z0-9]//g' \
    | grep -v '^$')

# ---------------------------------------------------------
# Step 3 — Count frequency and display top 10
# ---------------------------------------------------------

# Count how often each token appears:
# 1. sort alphabetically so identical words are grouped together.
# 2. uniq -c counts how many times each grouped word appears.
# 3. sort -rn sorts numerically (-n) and in reverse (-r) so highest counts appear first.
# 4. head -10 shows only the top 10 most frequent tokens.
top10=$(echo "$tokens" \
    | sort \
    | uniq -c \
    | sort -rn \
    | head -10)

# Display the results to the terminal for the user to see.
echo "Top 10 most frequent critical tokens:"
echo "$top10"

# ---------------------------------------------------------
# Step 4 — Save results to top10_critical.txt
# ---------------------------------------------------------

# Write the top 10 results to a file in the working directory.
# Using > overwrites the file if it already exists.
echo "$top10" > top10_critical.txt

# Print a confirmation message so the user knows the script succeeded.
echo "Results saved to top10_critical.txt"
