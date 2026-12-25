"
I start the workers of a pool on this machine, from a copy of the running image. A copy has the code of the image as it is, with what was never saved or committed, and is written in less time than a virtual machine takes to start.

	launcher := DsLauncher directory: aDirectory memory: 512 * 1024 * 1024 port: aPort secret: aSecret.
	launcher copyImage.
	launcher startWorker: 'worker 1'

With #imageFile: I start that image instead. It must have the library and the code of the tasks. This is the choice for an image that holds much data, which each copy would hold too.

The secret goes to the worker in a file that only this user can read: an argument of a process can be read by every user of the machine.
"
Class {
	#name : 'DsLauncher',
	#superclass : 'Object',
	#instVars : [
		'directory',
		'memory',
		'imageFile',
		'count',
		'port',
		'secret',
		'dataAddress',
		'dataSecret',
		'hasCopy',
		'dataEncrypts',
		'group'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'instance creation' }
DsLauncher class >> directory: aDirectory memory: bytes port: aPort secret: aSecret [

	^ self new
		  setDirectory: aDirectory
		  memory: bytes
		  port: aPort
		  secret: aSecret;
		  yourself
]

{ #category : 'accessing' }
DsLauncher class >> memoryOutsideOfOldSpace [
	"What a virtual machine uses next to the objects that have lived a while: the new objects, the compiled code, its own code and data."

	^ 80 * 1024 * 1024
]

{ #category : 'operations' }
DsLauncher >> close [
	"The workers go on: this only says that no other one will start."

	group close
]

{ #category : 'private' }
DsLauncher >> configurationOf: aName [
	"What goes between processes of this machine is not encrypted, unless they use the door that is open for the other machines."

	^ {
		  (#host -> self localHost).
		  (#port -> port).
		  (#secret -> secret).
		  (#encrypts -> false).
		  (#name -> aName).
		  (#storage -> directory fullName).
		  (#isCopy -> imageFile isNil).
		  (#dataHost -> self dataHost).
		  (#dataAddress -> dataAddress).
		  (#dataPort -> 0).
		  (#dataSecret -> dataSecret).
		  (#dataEncrypts -> dataEncrypts) } asDictionary
]

{ #category : 'accessing' }
DsLauncher >> copyFile [

	^ directory / ('copy-' , count printString , '.image')
]

{ #category : 'operations' }
DsLauncher >> copyImage [
	"Write a new copy."

	count := count + 1.
	(DsImageCopy to: self copyFile onStart: [ DsWorker startFromArguments: Smalltalk arguments ]) write.
	hasCopy := true.
	self removeOldCopies
]

{ #category : 'accessing' }
DsLauncher >> dataAddress: aByteArray secret: aSecret encrypts: aBoolean [
	"The workers let others read what they have, at this address and with this secret. Without me, only those of this machine."

	dataAddress := aByteArray.
	dataSecret := aSecret.
	dataEncrypts := aBoolean
]

{ #category : 'private' }
DsLauncher >> dataHost [
	"Where the workers of this machine find each other."

	^ dataAddress = #[ 0 0 0 0 ]
		  ifTrue: [ self localHost ]
		  ifFalse: [ NetNameResolver stringFromAddress: dataAddress ]
]

{ #category : 'operations' }
DsLauncher >> forgetCopy [
	"The code of this image has changed: the next worker starts from a new copy."

	hasCopy := false
]

{ #category : 'accessing' }
DsLauncher >> imageFile: aFileReference [
	"Start the workers from this image, and not from a copy of the running one."

	imageFile := aFileReference
]

{ #category : 'accessing' }
DsLauncher >> localHost [

	^ '127.0.0.1'
]

{ #category : 'operations' }
DsLauncher >> open [

	imageFile ifNil: [ DsSystem current checkImageIn: directory ].
	group open
]

{ #category : 'private' }
DsLauncher >> removeOldCopies [
	"The workers that started from them have read them whole, and one that has not is of no use any more. On Windows it keeps its copy open while it reads: that one goes with the next, or with my directory."

	directory files select: [ :each | each extension = 'image' and: [ each ~= self copyFile ] ] thenDo: [ :each |
			[ each ensureDelete ]
				on: Error
				do: [ :error | "It is still read" ] ]
]

{ #category : 'initialization' }
DsLauncher >> setDirectory: aDirectory memory: bytes port: aPort secret: aSecret [

	directory := aDirectory.
	memory := bytes.
	group := DsSystem current groupOf: aDirectory.
	port := aPort.
	secret := aSecret.
	count := 0.
	hasCopy := false.
	self dataAddress: #[ 127 0 0 1 ] secret: aSecret encrypts: false
]

{ #category : 'operations' }
DsLauncher >> startWorker: aName [
	"Answer the DsProcess of a new worker, which will connect to the pool."

	| arguments bytes log |
	(imageFile isNil and: [ hasCopy not ]) ifTrue: [ self copyImage ].
	bytes := memory - self class memoryOutsideOfOldSpace.
	log := directory / (aName , '.log').
	arguments := {
		             DsWorker commandName.
		             '--configuration'.
		             (self write: (self configurationOf: aName) for: aName) fullName }.
	^ imageFile
		  ifNil: [
				  DsProcess
					  startCopy: self copyFile
					  memory: bytes
					  arguments: arguments
					  log: log
					  group: group ]
		  ifNotNil: [ :file |
				  DsProcess
					  startImage: file
					  memory: bytes
					  arguments: arguments
					  log: log
					  group: group ]
]

{ #category : 'private' }
DsLauncher >> write: aDictionary for: aName [

	| file |
	file := directory / (aName , '.ston').
	file ensureDelete.
	file writeStreamDo: [ :stream | STON put: aDictionary onStream: stream ].
	^ file
]
