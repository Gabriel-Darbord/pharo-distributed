"
I tell whether the system can load a library.

	DsDynamicLinker uniqueInstance canLoad: 'libssl.so.3'

A call through uFFI does not tell it: when the virtual machine cannot load a library, it looks for the function in all that is loaded already, and may find it in another version.
"
Class {
	#name : 'DsDynamicLinker',
	#superclass : 'FFILibrary',
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'testing' }
DsDynamicLinker >> canLoad: aString [
	"The name or the path of a library. One that loads stays loaded."

	| resolveNow |
	resolveNow := 2.
	^ (self open: aString flags: resolveNow) isNull not
]

{ #category : 'accessing' }
DsDynamicLinker >> libraryName [
	"The function is in the virtual machine, or in what it is linked with."

	^ nil
]

{ #category : 'private' }
DsDynamicLinker >> open: aString flags: flags [

	^ self ffiCall: #( void * dlopen #( String aString , int flags ) )
]
