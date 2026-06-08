version 17
clear all
set more off
set linesize 255

* Run this file from the project root that contains data/dta/.
* It creates the public, non-confidential data files in submission_nature_code_data/data/.

do "Code/statacode/prepare_nature_submission_package.do"

