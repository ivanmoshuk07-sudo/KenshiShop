#pragma once
// Protect the individually registered MedicalSystem of each KenshiShop pet.
// The engine handles wounds, healing and ordinary knockouts.
namespace KSDog {
using CollapseFn=void(__fastcall*)(void*,bool,bool);
using EatFn=bool(__fastcall*)(void*,float,bool);
using DeclareFn=void(__fastcall*)(void*);
using MedicalFn=void*(__fastcall*)(void*);
using ReadFlagFn=bool(__fastcall*)(const void*);
using KnockoutFn=void(__fastcall*)(void*,float);

static CollapseFn originalCollapse=nullptr;
static EatFn originalEat=nullptr;
static DeclareFn originalDeclare=nullptr;
static MedicalFn medical=nullptr;
static ReadFlagFn isDead=nullptr, isUnconscious=nullptr;
static KnockoutFn knockout=nullptr;
static bool collapseReady=false, eatReady=false, declareReady=false;
static constexpr size_t deathOffset=0x164;

static bool protectedMedical(void* med) {
 if(!med)return false;
 AcquireSRWLockShared(&KSNoSever::registryLock);
 const auto found=KSNoSever::registry->find(med);
 const bool active=found!=KSNoSever::registry->end() && found->second.race==KSNoSever::dogRace;
 ReleaseSRWLockShared(&KSNoSever::registryLock);
 return active;
}
static void survive(void* med) {
 if(isDead(med))static_cast<unsigned char*>(med)[deathOffset]=0;
 if(!isUnconscious(med))knockout(med,10.0f);
}
static void __fastcall onCollapse(void* med,bool medic,bool agony) {
 originalCollapse(med,medic,agony);
 if(isDead(med) && protectedMedical(med))survive(med);
}
static bool __fastcall onEat(void* med,float amount,bool vampire) {
 return !protectedMedical(med) && originalEat(med,amount,vampire);
}
static void __fastcall onDeclare(void* character) {
 void* med=medical(character);
 if(protectedMedical(med))survive(med);
 else originalDeclare(character);
}
static void* resolve(HMODULE lib,KSNoSever::AddressFn address,const char* name) {
 const auto symbol=GetProcAddress(lib,name);
 return symbol?reinterpret_cast<void*>(address(reinterpret_cast<void*>(symbol))):nullptr;
}
static bool install() {
 if(collapseReady && eatReady && declareReady)return true;
 const HMODULE lib=GetModuleHandleA("KenshiLib.dll");if(!lib)return false;
 const auto address=reinterpret_cast<KSNoSever::AddressFn>(GetProcAddress(lib,"?GetRealAddress@KenshiLib@@YA_JPEAX@Z"));
 const auto add=reinterpret_cast<KSNoSever::HookFn>(GetProcAddress(lib,"?AddHook@KenshiLib@@YA?AW4HookStatus@1@PEAX0PEAPEAX@Z"));
 if(!address || !add)return false;
 void* accessor=resolve(lib,address,"?isDead@MedicalSystem@@QEBA_NXZ");
 // This immediate must match the actual accessor in the running game.
 // Refuse the feature before charging if its field layout is unfamiliar.
 const unsigned char readDead[]={0x0f,0xb6,0x81,0x64,0x01,0,0,0xc3};
 if(!accessor || std::memcmp(accessor,readDead,sizeof(readDead))!=0)return false;
 isDead=reinterpret_cast<ReadFlagFn>(accessor);
 isUnconscious=reinterpret_cast<ReadFlagFn>(resolve(lib,address,"?isUnconcious@MedicalSystem@@QEBA_NXZ"));
 knockout=reinterpret_cast<KnockoutFn>(resolve(lib,address,"?knockoutForceTimer@MedicalSystem@@QEAAXM@Z"));
 medical=reinterpret_cast<MedicalFn>(resolve(lib,address,"?getMedical@Character@@QEAAPEAVMedicalSystem@@XZ"));
 if(!isUnconscious || !knockout || !medical || !KSNoSever::install())return false;
 if(!KSNoSever::installOne(lib,address,add,"?declareDead@Character@@QEAAXXZ",reinterpret_cast<void*>(&onDeclare),reinterpret_cast<void**>(&originalDeclare),declareReady))return false;
 if(!KSNoSever::installOne(lib,address,add,"?gettingEaten@MedicalSystem@@QEAA_NM_N@Z",reinterpret_cast<void*>(&onEat),reinterpret_cast<void**>(&originalEat),eatReady))return false;
 return KSNoSever::installOne(lib,address,add,"?reassessCollapseMode@MedicalSystem@@QEAAX_N0@Z",reinterpret_cast<void*>(&onCollapse),reinterpret_cast<void**>(&originalCollapse),collapseReady);
}
static int ready(lua_State* L) {
 if(!install())return KSNoSever::fail(L,"BIM_NATIVE_PROTECTION_INSTALL_FAILED");
 KenshiLua::Push(L,true);return 1;
}
static int protect(lua_State* L) {
 void* med=KenshiLua::TestObject(L,1,"KenshiLua.MedicalSystem");
 const auto race=KenshiLua::GetString(L,2);
 if(!med || (race!="11700-KenshiShop.mod" && race!="11800-KenshiShop.mod"))
  return KSNoSever::fail(L,"PET_INVALID_MEDICAL_OR_RACE");
 if(!install())return KSNoSever::fail(L,"BIM_NATIVE_PROTECTION_INSTALL_FAILED");
 AcquireSRWLockExclusive(&KSNoSever::registryLock);
 try {
  (*KSNoSever::registry)[med]={KSNoSever::dogRace,0,0};
 } catch(...) {
  ReleaseSRWLockExclusive(&KSNoSever::registryLock);
  return KSNoSever::fail(L,"BIM_PROTECTION_REGISTRATION_FAILED");
 }
 ReleaseSRWLockExclusive(&KSNoSever::registryLock);
 KenshiLua::Push(L,true);return 1;
}
}
