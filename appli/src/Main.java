package pe.william.build;
import android.app.Activity; import android.content.Intent; import android.graphics.Color; import android.graphics.Typeface; import android.graphics.drawable.GradientDrawable; import android.net.Uri; import android.os.Build; import android.os.Bundle; import android.view.Gravity; import android.view.View; import android.widget.*;
public class Main extends Activity implements View.OnClickListener {
  int d(int v){ return (int)(v*getResources().getDisplayMetrics().density); }
  TextView t(LinearLayout l,String s,int sp,int c,int top){ TextView v=new TextView(this); v.setText(s); v.setTextSize(sp); v.setTextColor(c); v.setGravity(Gravity.CENTER); LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-1,-2); p.topMargin=d(top); l.addView(v,p); return v; }
  public void onCreate(Bundle b){ super.onCreate(b);
    LinearLayout l=new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setGravity(Gravity.CENTER); l.setPadding(d(32),d(32),d(32),d(32)); l.setBackgroundColor(Color.rgb(14,16,20));
    ImageView i=new ImageView(this); i.setImageResource(R.drawable.icon); l.addView(i,new LinearLayout.LayoutParams(d(96),d(96)));
    t(l,"Build by William M.",28,Color.WHITE,24).setTypeface(Typeface.DEFAULT_BOLD);
    t(l,"HyperOS 3.1  \u00b7  "+Build.MODEL+"\nAndroid "+Build.VERSION.RELEASE,16,Color.rgb(170,178,190),12);
    TextView k=t(l,"LinkedIn",17,Color.WHITE,36); k.setPadding(d(16),d(14),d(16),d(14)); GradientDrawable g=new GradientDrawable(); g.setColor(Color.rgb(10,102,194)); g.setCornerRadius(d(26)); k.setBackground(g); k.setOnClickListener(this);
    t(l,"Portage de base : @dykssvayuuser\nBase mat\u00e9rielle : LineageOS, noyau inkypen",12,Color.rgb(120,128,140),32);
    setContentView(l); }
  public void onClick(View v){ try{ startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse("https://www.linkedin.com/in/william-moulin"))); }catch(Exception e){ Toast.makeText(this,"Aucun navigateur",Toast.LENGTH_SHORT).show(); } }
}
