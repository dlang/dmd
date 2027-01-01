module field_init;

immutable uint anchor = 23;

enum Mode
{
    off,
    on,
}

class Base
{
    short inherited = 7;
}

class Settings : Base
{
    uint value = 4242;
    char implicitDefault;
    char[3] buffer = 'a';
    const(uint)* address = &anchor;
    Mode mode = Mode.on;
    uint uninitialized = void;
    static uint nonField = 1;
}

alias Field = Settings.value;
static assert(Field.init == 4242);
static assert(Settings.value.init == 4242);
static assert(typeof(Settings.value).init == 0);
static assert(Settings.tupleof[0].init == 4242);
static assert(Settings.inherited.init == 7);
static assert(is(typeof(Settings.inherited.init) == short));
static assert(Settings.implicitDefault.init == char.init);
static assert(Settings.buffer.init == ['a', 'a', 'a']);
static assert(Settings.address.init is &anchor);
static assert(Settings.mode.init == Mode.on);
static assert(!__traits(compiles, Settings.uninitialized.init));
static assert(Settings.nonField.init == 0);

Settings notEvaluated() { assert(0); }
static assert(notEvaluated().value.init == 4242);
const(uint)* savedAddress = Settings.address.init;

struct Point
{
    uint x = 8;
}

struct Example
{
    Point point = { x: 4 };
    Point implicitPoint;
}

static assert(Example.point.init.x == 4);
static assert(Example.implicitPoint.init.x == 8);

template initializer(alias field)
{
    enum initializer = field.init;
}

static assert(initializer!(Settings.value) == 4242);
