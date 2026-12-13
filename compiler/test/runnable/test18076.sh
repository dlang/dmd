#!/usr/bin/env bash

output_file=${OUTPUT_BASE}.log

echo 'import core.stdc.stdio; void main() { puts("Success"); }' | \
	$DMD -m${MODEL} -run - > ${output_file}
grep -q 'Success' ${output_file}

rm_retry "${output_file}"

# https://github.com/dlang/dmd/issues/24146
mkdir -p ${OUTPUT_BASE}
echo 'void main() {}' | $DMD -m${MODEL} -c -od=${OUTPUT_BASE} -
ls "${OUTPUT_BASE}" | grep -q "^__stdin_.*${OBJ}$"

rm_retry -r "${OUTPUT_BASE}"
