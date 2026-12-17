#import "../Audio/Route.m"
#include <assert.h>
int main(void) {
  rate=44100;
  float input[1024],output[1024];
  AudioBufferList in={1,{{2,sizeof input,input}}},out={1,{{2,sizeof output,output}}};
  for(int i=0;i<512;i++)input[2*i]=input[2*i+1]=sinf(i*.27)*.1f;
  for(int sign=-1;sign<=1;sign+=2){
    routeTurn(sign*75);
    for(int i=0;i<24;i++)render(0,NULL,&in,NULL,&out,NULL,NULL);
    float energy[2]={0};
    for(int i=0;i<1024;i++)energy[i%2]+=fabsf(output[i]);
    printf("Yaw %d left %.2f right %.2f\n",sign*75,energy[0],energy[1]);
    assert((energy[1]-energy[0])*sign>1);
  }
  assert(routeFrames()==48*512 && routeSignal());
}
