program ICOStartDesktop;

uses
  FMX.Forms,
  Desktop.ProbeForm in 'Desktop.ProbeForm.pas';

begin
  Application.Initialize;
  Application.CreateForm(TDesktopProbeForm, DesktopProbeForm);
  Application.Run;
end.
