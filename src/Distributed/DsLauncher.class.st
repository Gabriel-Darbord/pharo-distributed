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
		'dataEncrypts'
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

{ #category : 'private' }
DsLauncher >> configurationOf: aName [
	"What goes between processes of this machine is not encrypted."

	| configuration |
	configuration := {
		                 (#host -> '127.0.0.1').
		                 (#port -> port).
		                 (#secret -> secret).
		                 (#encrypts -> false).
		                 (#name -> aName).
		                 (#storage -> directory fullName).
		                 (#isCopy -> imageFile isNil) } asDictionary.
	dataSecret ifNotNil: [
			configuration
				at: #dataAddress put: dataAddress;
				at: #dataPort put: 0;
				at: #dataSecret put: dataSecret;
				at: #dataEncrypts put: dataEncrypts ].
	^ configuration
]

{ #category : 'accessing' }
DsLauncher >> copyFile [

	^ directory / ('copy-' , count printString , '.image')
]

{ #category : 'operations' }
DsLauncher >> copyImage [
	"Write a new copy. The one before it can go: the workers that started from it have read it whole, and one that has not is of no use any more."

	| old |
	old := self copyFile.
	count := count + 1.
	(DsImageCopy to: self copyFile onStart: [ DsWorker startFromArguments: Smalltalk arguments ]) write.
	hasCopy := true.
	old ensureDelete
]

{ #category : 'accessing' }
DsLauncher >> dataAddress: aByteArray secret: aSecret encrypts: aBoolean [
	"The workers let those of other machines read what they wrote, at this address and with this secret."

	dataAddress := aByteArray.
	dataSecret := aSecret.
	dataEncrypts := aBoolean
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

{ #category : 'initialization' }
DsLauncher >> setDirectory: aDirectory memory: bytes port: aPort secret: aSecret [

	directory := aDirectory.
	memory := bytes.
	port := aPort.
	secret := aSecret.
	count := 0.
	hasCopy := false
]

{ #category : 'operations' }
DsLauncher >> startWorker: aName [
	"Answer the DsProcess of a new worker, which will connect to the pool."

	| configuration |
	(imageFile isNil and: [ hasCopy not ]) ifTrue: [ self copyImage ].
	configuration := self write: (self configurationOf: aName) for: aName.
	^ DsProcess
		  startImage: (imageFile ifNil: [ self copyFile ])
		  memory: memory - self class memoryOutsideOfOldSpace
		  arguments: {
				  DsWorker commandName.
				  '--configuration'.
				  configuration fullName }
		  log: directory / (aName , '.log')
]

{ #category : 'private' }
DsLauncher >> write: aDictionary for: aName [

	| file |
	file := directory / (aName , '.ston').
	file ensureDelete.
	file writeStreamDo: [ :stream | STON put: aDictionary onStream: stream ].
	^ file
]
