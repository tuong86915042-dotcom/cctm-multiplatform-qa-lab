package lab.upgrade;
import android.app.Activity;
import android.os.Bundle;
import android.webkit.WebView;
import android.webkit.JavascriptInterface;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
public class MainActivity extends Activity {
  public class Reporter {
    @JavascriptInterface public void report(String value) {
      try (FileOutputStream out = openFileOutput("report.tmp", MODE_PRIVATE)) {
        out.write(value.getBytes(java.nio.charset.StandardCharsets.UTF_8));
      } catch(Exception e) { throw new RuntimeException(e); }
      if (!new File(getFilesDir(), "report.tmp").renameTo(new File(getFilesDir(), "report.json"))) throw new RuntimeException("report rename failed");
    }
  }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    String mode=getIntent().getStringExtra("mode"), token=getIntent().getStringExtra("token"), request=getIntent().getStringExtra("request");
    if(mode==null || !mode.matches("seed|read|add|damage") || token==null || !token.matches("[a-f0-9]{32}") || request==null || !request.matches("[a-f0-9]{32}")) {finish();return;}
    WebView w=new WebView(this); w.getSettings().setJavaScriptEnabled(true); w.getSettings().setDomStorageEnabled(true);
    w.getSettings().setBlockNetworkLoads(true); w.addJavascriptInterface(new Reporter(), "LabReport"); setContentView(w);
    String cfg="window.cfg={vc:"+BuildConfig.LAB_VC+",mode:"+JSONObject.quote(mode)+",token:"+JSONObject.quote(token)+",request:"+JSONObject.quote(request)+"};";
    try(java.io.InputStream in=getAssets().open("probe.js")) {
      java.io.ByteArrayOutputStream buf=new java.io.ByteArrayOutputStream(); byte[] a=new byte[4096]; int n; while((n=in.read(a))!=-1)buf.write(a,0,n);
      w.loadDataWithBaseURL("https://appassets.androidplatform.net/", "<html><body>Upgrade fixture<script>"+cfg+buf.toString("UTF-8")+"</script></body></html>","text/html","UTF-8",null);
    }catch(Exception e){throw new RuntimeException(e);}
  }
}
