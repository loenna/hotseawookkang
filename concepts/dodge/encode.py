import threading
threading.stack_size(16777216)
def encode():
 import ctypes as c,os
 path=r'C:\Program Files\Blender Foundation\Blender 4.3\blender.shared'
 h=os.add_dll_directory(path)
 lib=c.CDLL(path+r'\sndfile.dll')
 class Info(c.Structure):
  _fields_=[('frames',c.c_longlong),('rate',c.c_int),('channels',c.c_int),('format',c.c_int),('sections',c.c_int),('seek',c.c_int)]
 lib.sf_open.restype=c.c_void_p
 raw=open('concepts/dodge/aftergrid.f32','rb').read()
 info=Info(0,44100,2,0x200060)
 file=c.c_void_p(lib.sf_open(b'games/dodge/audio/aftergrid.ogg',0x20,c.byref(info)))
 assert file.value
 lib.sf_writef_float.restype=c.c_longlong
 for i in range(0,len(raw),32768):
  block=raw[i:i+32768]
  assert lib.sf_writef_float(file,block,c.c_longlong(len(block)//8))==len(block)//8
 lib.sf_close(file)
t=threading.Thread(target=encode)
t.start()
t.join()
