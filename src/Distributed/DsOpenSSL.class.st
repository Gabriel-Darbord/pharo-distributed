"
I find OpenSSL for my two subclasses, which call its two libraries: DsLibCrypto and DsLibSSL.

	DsOpenSSL version. ""'3' or '1.1'""
	DsLibSSL uniqueInstance libraryName

- macOS: the files that the virtual machine brings.
- Linux: OpenSSL 3 of the system first, because the system keeps it up to date. Then OpenSSL 1.1, which the virtual machine brings.

I only look for files whose name says their version. On Linux the virtual machine also has an OpenSSL 1.0, which knows no TLS 1.3, and macOS ends a program that loads a libssl without a version.

OpenSSL keeps its errors in one list, and all the processes of an image share it. So a call and the question why it failed belong together in one block for critical:. Such a block never waits for the network and never signals an error.
"
Class {
	#name : 'DsOpenSSL',
	#superclass : 'FFILibrary',
	#classVars : [
		'Lock',
		'Version'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'executing' }
DsOpenSSL class >> critical: aBlock [
	"One process at a time, for all connections. See my comment."

	^ Lock critical: aBlock
]

{ #category : 'finding' }
DsOpenSSL class >> findVersion [

	^ self versions
		  detect: [ :version | self libraries allSatisfy: [ :library | (library fileOfVersion: version) isNotNil ] ]
		  ifNone: [ self signalNotFound ]
]

{ #category : 'private' }
DsOpenSSL class >> forgetSession [
	"A process of the image that was saved may have held the lock."

	Lock := Mutex new.
	Version := nil
]

{ #category : 'class initialization' }
DsOpenSSL class >> initialize [

	SessionManager default registerUserClassNamed: self name.
	self forgetSession
]

{ #category : 'finding' }
DsOpenSSL class >> libraries [

	^ {
		  DsLibCrypto uniqueInstance.
		  DsLibSSL uniqueInstance }
]

{ #category : 'finding' }
DsOpenSSL class >> signalNotFound [

	DsTlsFailure signal:
		('Connections between machines are encrypted, and no OpenSSL was found for that. These files were looked for: {1}. A pool that is told to listen unprotected does without'
			 format: { (', ' join: (self versions flatCollect: [ :version | DsLibSSL uniqueInstance candidatesOfVersion: version ])) })
]

{ #category : 'system startup' }
DsOpenSSL class >> startUp: isStarting [
	"The files may be others where the image starts now."

	isStarting ifTrue: [ self forgetSession ]
]

{ #category : 'finding' }
DsOpenSSL class >> version [
	"Answer the first version of which both libraries are there."

	^ Version ifNil: [ Version := self findVersion ]
]

{ #category : 'generated' }
DsOpenSSL class >> versions [
	"The best first."

	^ #( '3' '1.1' )
]

{ #category : 'accessing' }
DsOpenSSL >> baseName [

	^ self subclassResponsibility
]

{ #category : 'private' }
DsOpenSSL >> candidatesOfVersion: aString [

	^ OSPlatform current isMacOS
		  ifTrue: [ self macCandidatesOfVersion: aString ]
		  ifFalse: [ self unixCandidatesOfVersion: aString ]
]

{ #category : 'private' }
DsOpenSSL >> fileOfVersion: aString [
	"Answer nil when there is none."

	^ (self candidatesOfVersion: aString) detect: [ :each | DsDynamicLinker uniqueInstance canLoad: each ] ifNone: [ nil ]
]

{ #category : 'accessing' }
DsOpenSSL >> libraryName [

	^ self fileOfVersion: self class version
]

{ #category : 'private' }
DsOpenSSL >> macCandidatesOfVersion: aString [

	^ { (Smalltalk vm binary parent / 'Plugins' / ('{1}.{2}.dylib' format: {
			    self baseName.
			    aString })) fullName }
]

{ #category : 'private' }
DsOpenSSL >> unixCandidatesOfVersion: aString [
	"The system looks for a name without a directory in its own ones."

	| name |
	name := '{1}.so.{2}' format: {
			        self baseName.
			        aString }.
	^ {
		  name.
		  (Smalltalk vm binary parent / name) fullName.
		  (Smalltalk vm binary parent / 'lib' / name) fullName }
]
