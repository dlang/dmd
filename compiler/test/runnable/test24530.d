// https://github.com/dlang/dmd/issues/24530

enum { ONE = 1 }

__gshared Exception x, y;

void pick(int c) { throw c == ONE ? x : y; }

void dirty() { int[16] a = 2; }

void main()
{
    x = new Exception("x");
    y = new Exception("y");

    dirty();
    try pick(1);
    catch (Exception e) assert(e is x);

    dirty();
    try pick(2);
    catch (Exception e) assert(e is y);
}
