{ an exception that is not handled by the "on" clauses of an inner try block
  has to reach the handlers of an enclosing try block in the same routine }
{$mode objfpc}
uses
  sysutils;

type
  ea=class(exception);
  eb=class(exception);
  ec=class(exception);

var
  log: ansistring;

procedure fail(n: longint);
begin
  if n=1 then
    raise ea.create('a');
  if n=2 then
    raise eb.create('b');
  if n=3 then
    raise ec.create('c');
end;

procedure nested(n: longint);
begin
  try
    try
      fail(n);
      log:=log+'0';
    except
      on ea do
        log:=log+'a';
    end;
    log:=log+'-';
  except
    on e: eb do
      log:=log+e.message+'B';
    on e: exception do
      log:=log+e.message+'E';
  end;
end;

procedure nestedloop(n: longint);
var
  i: longint;
begin
  for i:=1 to 2 do
    try
      try
        fail(n);
      except
        on ea do
          break;
      end;
      log:=log+'n';
    except
      on e: exception do
        begin
          if n=3 then
            raise;
          log:=log+e.message;
        end;
    end;
end;

procedure infinally(n: longint);
begin
  try
    try
      try
        fail(n);
      except
        on ea do
          log:=log+'a';
      end;
    finally
      log:=log+'f';
    end;
  except
    log:=log+'x';
  end;
end;

procedure inhandler(n: longint);
begin
  try
    try
      fail(1);
    except
      on ea do
        try
          fail(n);
        except
          on eb do
            log:=log+'b';
        end;
    end;
  except
    on e: ec do
      log:=log+e.message;
  end;
end;

procedure check(const s: ansistring);
begin
  if log<>s then
    begin
      writeln('got ',log,', expected ',s);
      halt(1);
    end;
  if exceptobject<>nil then
    halt(2);
  log:='';
end;

begin
  nested(0); nested(1); nested(2); nested(3);
  check('0-a-bBcE');
  nestedloop(0); nestedloop(1); nestedloop(2);
  check('nnbb');
  try
    nestedloop(3);
  except
    on e: ec do
      log:=log+'!'+e.message;
  end;
  check('!c');
  infinally(1); infinally(2);
  check('affx');
  inhandler(2); inhandler(3);
  check('bc');
end.
