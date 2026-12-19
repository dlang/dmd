// https://github.com/dlang/dmd/issues/24262

void ice1() { auto s = cast(byte[4])0; }
void ice2() { auto s = cast(int[2])0L; }
